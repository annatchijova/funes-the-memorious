#!/bin/sh
# Generate showcase/minimal/src/cases.json from real executions.
#
# Every field this script writes is observed: a real command is run, its exit
# status and output are read back, and the independent verifier is executed
# against the resulting bundle. Nothing here is hand-written case text
# pretending to be a run (docs/TEST-CASES.md, "Real data policy").
#
# QNX cases are emitted from what `funes doctor` actually reports. They are
# never promoted from the fake-qcc contract harness.
set -eu
cd "$(dirname "$0")/.." || exit 1

FUNES=./bin/funes
VERIFY=./bin/funes-verify
FINAL_OUT=showcase/minimal/src/cases.json

if [ ! -x "$FUNES" ] || [ ! -x "$VERIFY" ]; then
    echo "gen_cases: build first (make)" >&2
    exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/work"
OUT="$TMP/cases.json"

# A published C08 record can only be reproduced from the bundle that produced
# it. Regenerating without that bundle silently downgrades C08 back to BLOCKED
# and drops real, independently verified QNX evidence from the UI, so refuse
# rather than quietly destroy it. Set FUNES_DROP_QNX_CASE=1 to do it on purpose.
if [ -z "${QNX_CASE_BUNDLE:-}" ] && [ -f "$FINAL_OUT" ] &&
   grep -q '"id": "C08"' "$FINAL_OUT" &&
   grep -q '"recorded QNX host presence", "value": "1"' "$FINAL_OUT"; then
    if [ "${FUNES_DROP_QNX_CASE:-0}" != "1" ]; then
        echo "gen_cases: $FINAL_OUT already carries a real QNX build record for C08." >&2
        echo "gen_cases: re-run with QNX_CASE_BUNDLE=<retained bundle> and" >&2
        echo "gen_cases: QNX_CASE_TARGET_FLAGS=<validated target> to keep it," >&2
        echo "gen_cases: or FUNES_DROP_QNX_CASE=1 to deliberately discard it." >&2
        exit 1
    fi
    echo "gen_cases: FUNES_DROP_QNX_CASE=1 -- discarding the published C08 QNX record" >&2
fi

# Verify an explicitly supplied bundle before touching the published snapshot.
if [ -n "${QNX_CASE_BUNDLE:-}" ]; then
    if ! "$VERIFY" "$QNX_CASE_BUNDLE" >"$TMP/qnx-verify.txt" 2>&1; then
        echo "gen_cases: supplied QNX bundle failed verification" >&2
        cat "$TMP/qnx-verify.txt" >&2
        exit 1
    fi
    if ! grep -Fx 'build.exit_status=0' "$QNX_CASE_BUNDLE/manifest.txt" >/dev/null ||
       ! grep -Fx 'artifact_count=1' "$QNX_CASE_BUNDLE/manifest.txt" >/dev/null ||
       ! grep -Fx 'artifact.0.role=target-executable' "$QNX_CASE_BUNDLE/manifest.txt" >/dev/null ||
       ! grep -Fx 'qnx.host_present=1' "$QNX_CASE_BUNDLE/manifest.txt" >/dev/null; then
        echo "gen_cases: supplied bundle lacks a successful QNX host build record" >&2
        exit 1
    fi
    if [ -z "${QNX_CASE_TARGET_FLAGS:-}" ]; then
        echo "gen_cases: set QNX_CASE_TARGET_FLAGS to the validated target selection" >&2
        exit 1
    fi
    QNX_TARGET_ARG=$(printf 'QNX_TARGET_FLAGS=%s' "$QNX_CASE_TARGET_FLAGS" | od -An -tx1 | tr -d ' \n')
    if ! grep -Fx "build.argv.6.hex=$QNX_TARGET_ARG" "$QNX_CASE_BUNDLE/manifest.txt" >/dev/null; then
        echo "gen_cases: target selection does not match recorded build argv" >&2
        exit 1
    fi
fi

# Bundle paths are host- and run-specific. They are rewritten to $WORK so the
# published data shows the command shape without leaking the temp directory.
redact() { sed -e "s|$TMP|\$WORK|g" -e "s|$PWD|.|g"; }

jesc() {
    printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\000-\037'
}

FIRST_CASE=1
CASE_OPEN=0

case_begin() {
    # case_begin ID TITLE STATE STATUS_LABEL SUMMARY COMMAND
    [ "$FIRST_CASE" -eq 1 ] || printf ',\n' >>"$OUT"
    FIRST_CASE=0
    CASE_OPEN=1
    FIRST_OBS=1
    printf '    {\n' >>"$OUT"
    printf '      "id": "%s",\n' "$(jesc "$1")" >>"$OUT"
    printf '      "title": "%s",\n' "$(jesc "$2")" >>"$OUT"
    printf '      "state": "%s",\n' "$(jesc "$3")" >>"$OUT"
    printf '      "statusLabel": "%s",\n' "$(jesc "$4")" >>"$OUT"
    printf '      "summary": "%s",\n' "$(jesc "$5")" >>"$OUT"
    printf '      "command": "%s",\n' "$(jesc "$(printf '%s' "$6" | redact)")" >>"$OUT"
    printf '      "observed": [\n' >>"$OUT"
}

obs() {
    # obs LABEL VALUE -- one observed fact read back from a real run
    [ "$FIRST_OBS" -eq 1 ] || printf ',\n' >>"$OUT"
    FIRST_OBS=0
    printf '        { "label": "%s", "value": "%s" }' \
        "$(jesc "$1")" "$(jesc "$(printf '%s' "$2" | redact)")" >>"$OUT"
}

verifier_begin() {
    # verifier_begin COMMAND EXIT_STATUS
    printf '\n      ],\n' >>"$OUT"
    printf '      "verifier": {\n' >>"$OUT"
    printf '        "command": "%s",\n' "$(jesc "$(printf '%s' "$1" | redact)")" >>"$OUT"
    printf '        "exitStatus": %s,\n' "$2" >>"$OUT"
    printf '        "lines": [\n' >>"$OUT"
    FIRST_VLINE=1
}

vline() {
    [ "$FIRST_VLINE" -eq 1 ] || printf ',\n' >>"$OUT"
    FIRST_VLINE=0
    printf '          "%s"' "$(jesc "$(printf '%s' "$1" | redact)")" >>"$OUT"
}

# vlines_from FILE PATTERN -- copy the real verifier lines matching PATTERN
vlines_from() {
    grep -E "$2" "$1" | while IFS= read -r line; do
        printf '%s\n' "$line"
    done >"$TMP/.vsel"
    while IFS= read -r line; do vline "$line"; done <"$TMP/.vsel"
}

# verifier_none -- emitted when no bundle exists, so no verifier was run.
# The UI must say so rather than display invented verifier output.
verifier_none() {
    printf '\n      ],\n' >>"$OUT"
    printf '      "verifier": null,\n' >>"$OUT"
    NO_VERIFIER=1
}

case_end() {
    # case_end PROVES DOES_NOT_PROVE
    if [ "${NO_VERIFIER:-0}" -eq 0 ]; then
        printf '\n        ]\n      },\n' >>"$OUT"
    fi
    NO_VERIFIER=0
    printf '      "proves": "%s",\n' "$(jesc "$1")" >>"$OUT"
    printf '      "doesNotProve": "%s"\n' "$(jesc "$2")" >>"$OUT"
    printf '    }' >>"$OUT"
    CASE_OPEN=0
}

manifest_field() {
    # manifest_field BUNDLE KEY
    grep "^$2=" "$1/manifest.txt" | head -n 1 | cut -d= -f2-
}

# ---------------------------------------------------------------- provenance

KERNEL=$(uname -srm)
COMPILER=$(gcc --version | head -n 1)
COMMIT=$(git rev-parse HEAD 2>/dev/null || printf 'unknown')
if [ -n "$(git status --porcelain 2>/dev/null)" ]; then DIRTY=true; else DIRTY=false; fi
COLLECTOR_SHA=$(sha256sum "$FUNES" | cut -d' ' -f1)
VERIFIER_SHA=$(sha256sum "$VERIFY" | cut -d' ' -f1)
$FUNES doctor >"$TMP/doctor.txt" 2>&1
QNX_STATUS=$(grep "^qnx_toolchain_status=" "$TMP/doctor.txt" | cut -d= -f2-)
[ -n "$QNX_STATUS" ] || QNX_STATUS=UNREPORTED

# The limitation sentence shown in the UI is the verifier's own, read back from
# a real verifier run, not a paraphrase written for the page.
$FUNES capture --out "$TMP/bprov" -- /bin/true >"$TMP/capprov.log" 2>&1
$VERIFY "$TMP/bprov" >"$TMP/vprov.txt" 2>&1
LIMITATIONS=$(grep "^limitations=" "$TMP/vprov.txt" | cut -d= -f2-)

mkdir -p "$(dirname "$OUT")"
: >"$OUT"
{
    printf '{\n'
    printf '  "schema": "funes-evidence-cases/1",\n'
    printf '  "generatedAtUtc": "%s",\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '  "generatedBy": "scripts/gen_cases.sh",\n'
    printf '  "provenance": {\n'
    printf '    "hostKernel": "%s",\n' "$(jesc "$KERNEL")"
    printf '    "compiler": "%s",\n' "$(jesc "$COMPILER")"
    printf '    "sourceCommit": "%s",\n' "$COMMIT"
    printf '    "sourceDirty": %s,\n' "$DIRTY"
    printf '    "collectorSha256": "%s",\n' "$COLLECTOR_SHA"
    printf '    "verifierSha256": "%s",\n' "$VERIFIER_SHA"
    printf '    "qnxToolchainStatus": "%s"\n' "$(jesc "$QNX_STATUS")"
    printf '  },\n'
    printf '  "verifierLimitations": "%s",\n' "$(jesc "$LIMITATIONS")"
    printf '  "cases": [\n'
} >>"$OUT"

# ------------------------------------------------- C01 real host build succeeds

cp examples/host-hello/main.c "$TMP/work/main.c"
$FUNES capture --out "$TMP/b01" --source "$TMP/work/main.c" \
    --artifact "$TMP/work/app:target-executable" \
    -- gcc -std=c11 -Wall -Wextra -Werror -O2 -o "$TMP/work/app" "$TMP/work/main.c" \
    >"$TMP/c01.log" 2>&1
C01_EXIT=$?
ART=$(manifest_field "$TMP/b01" artifact.0.sha256)
$FUNES add-test --bundle "$TMP/b01" --artifact-sha256 "$ART" --name host-selftest \
    -- "$TMP/work/app" --selftest >"$TMP/c01t.log" 2>&1
C01_TEST_EXIT=$?
$VERIFY "$TMP/b01" >"$TMP/v01.txt" 2>&1
C01_VEXIT=$?

case_begin C01 "Real host build succeeds" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "A real compiler produced a real artifact, the collector captured the run, and the independent verifier accepted the bundle offline." \
    "funes capture --out \$WORK/b01 --source \$WORK/work/main.c --artifact \$WORK/work/app:target-executable -- gcc -std=c11 -Wall -Wextra -Werror -O2 -o \$WORK/work/app \$WORK/work/main.c"
obs "collector exit status" "$C01_EXIT"
obs "build exit status recorded" "$(manifest_field "$TMP/b01" build.exit_status)"
obs "artifact SHA-256" "$ART"
obs "observed test exit status" "$C01_TEST_EXIT"
obs "test runtime token" "$(manifest_field "$TMP/b01" test.0.runtime)"
verifier_begin "funes-verify \$WORK/b01" "$C01_VEXIT"
vlines_from "$TMP/v01.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "The recorded host build and its observed test are internally consistent and independently verifiable." \
    "Nothing about a QNX target build, target execution, or software safety."

# --------------------------------------------------- C02 real build fails

cp examples/host-hello/main.c "$TMP/work/broken.c"
printf 'this is not valid C;\n' >>"$TMP/work/broken.c"
if $FUNES capture --out "$TMP/b02" --source "$TMP/work/broken.c" \
    -- gcc -std=c11 -Wall -Wextra -Werror -O2 -o "$TMP/work/broken" "$TMP/work/broken.c" \
    >"$TMP/c02.log" 2>&1; then
    C02_EXIT=0
else
    C02_EXIT=$?
fi
$VERIFY "$TMP/b02" >"$TMP/v02.txt" 2>&1
C02_VEXIT=$?
C02_STDERR_BLOB=$(grep -c '^blob\.' "$TMP/b02/manifest.txt")

case_begin C02 "Real build fails" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "A genuinely broken source file was compiled. The compiler failed, and the failure was sealed as evidence instead of being discarded." \
    "funes capture --out \$WORK/b02 --source \$WORK/work/broken.c -- gcc -std=c11 -Wall -Wextra -Werror -O2 -o \$WORK/work/broken \$WORK/work/broken.c"
obs "collector exit status (mirrors gcc)" "$C02_EXIT"
obs "build exit status recorded" "$(manifest_field "$TMP/b02" build.exit_status)"
obs "captured output blobs" "$C02_STDERR_BLOB"
obs "artifact records" "$(grep -c '^artifact\.' "$TMP/b02/manifest.txt")"
verifier_begin "funes-verify \$WORK/b02" "$C02_VEXIT"
vlines_from "$TMP/v02.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "A failed build was observed and preserved verbatim; the bundle is still integrity-valid as a record of that failure." \
    "That the code can be built. A verifiable bundle is not a passing build."

# ----------------------------------------------- C03 real test fails

if $FUNES add-test --bundle "$TMP/b01" --artifact-sha256 "$ART" --name host-fail \
    -- "$TMP/work/app" fail >"$TMP/c03.log" 2>&1; then
    C03_EXIT=0
else
    C03_EXIT=$?
fi
$VERIFY "$TMP/b01" >"$TMP/v03.txt" 2>&1
C03_VEXIT=$?

case_begin C03 "Real test failure is preserved" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "The fixture's real failing path ran against the captured artifact. Exit code 3 is recorded verbatim and the bundle still verifies as evidence of that failure." \
    "funes add-test --bundle \$WORK/b01 --artifact-sha256 <artifact> --name host-fail -- \$WORK/work/app fail"
obs "collector exit status (mirrors the test)" "$C03_EXIT"
obs "test exit status recorded" "$(manifest_field "$TMP/b01" test.1.exit_status)"
obs "test origin" "$(manifest_field "$TMP/b01" test.1.origin)"
obs "artifact association" "$(manifest_field "$TMP/b01" test.1.artifact_sha256)"
verifier_begin "funes-verify \$WORK/b01" "$C03_VEXIT"
vlines_from "$TMP/v03.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "An observed failure is kept inside a valid bundle instead of being laundered into success." \
    "That every test passed, or that coverage is complete."

# ------------------------------------------------ C04 real timeout

START=$(date +%s)
if $FUNES capture --out "$TMP/b04" --timeout-sec 1 -- sleep 30 >"$TMP/c04.log" 2>&1; then
    C04_EXIT=0
else
    C04_EXIT=$?
fi
END=$(date +%s)
C04_WALL=$((END - START))
$VERIFY "$TMP/b04" >"$TMP/v04.txt" 2>&1
C04_VEXIT=$?

case_begin C04 "Real command times out" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "A real 30-second command was run under a 1-second timeout. It was killed, not abandoned, and the kill is recorded as a signal rather than as a result." \
    "funes capture --out \$WORK/b04 --timeout-sec 1 -- sleep 30"
obs "wall-clock seconds for the whole capture" "$C04_WALL"
obs "recorded elapsed_ms" "$(manifest_field "$TMP/b04" build.elapsed_ms)"
obs "signaled" "$(manifest_field "$TMP/b04" build.signaled)"
obs "signal" "$(manifest_field "$TMP/b04" build.signal)"
obs "collector exit status" "$C04_EXIT"
verifier_begin "funes-verify \$WORK/b04" "$C04_VEXIT"
vlines_from "$TMP/v04.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "The process was terminated at the bound and the termination itself is evidence." \
    "Anything about what the command would have produced if allowed to finish."

# ------------------------------------------- C05 real bundle mutation rejected

cp -r "$TMP/b01" "$TMP/b05"
MUT_BLOB="blobs/sha256/$ART"
printf 'X' >>"$TMP/b05/$MUT_BLOB"
if $VERIFY "$TMP/b05" >"$TMP/v05.txt" 2>&1; then
    C05_VEXIT=0
else
    C05_VEXIT=$?
fi

case_begin C05 "Real bundle mutation is rejected" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "A disposable copy of the real C01 bundle had one byte appended to a recorded blob. The verifier names the mismatch and exits non-zero." \
    "printf X >> \$WORK/b05/blobs/sha256/<artifact-digest>  &&  funes-verify \$WORK/b05"
obs "mutation applied" "1 byte appended to the recorded artifact blob"
obs "verifier exit status" "$C05_VEXIT"
obs "bytes changed in the bundle" "1"
verifier_begin "funes-verify \$WORK/b05" "$C05_VEXIT"
vlines_from "$TMP/v05.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "The verifier detects post-capture changes to recorded bytes and fails closed." \
    "That the original producer or host was honest. Integrity is not provenance of intent."

# ------------------------------------------ C06 real signer is wrong or replaced

cp -r "$TMP/b01" "$TMP/b06"
$FUNES keygen --out "$TMP/seedA" --pub-out "$TMP/pubA" >"$TMP/kgA.log" 2>&1
$FUNES keygen --out "$TMP/seedB" --pub-out "$TMP/pubB" >"$TMP/kgB.log" 2>&1
$FUNES sign --bundle "$TMP/b06" --key "$TMP/seedA" >"$TMP/c06sign.log" 2>&1
C06_SIGN_EXIT=$?
$VERIFY --trusted-key "$TMP/pubA" "$TMP/b06" >"$TMP/v06a.txt" 2>&1
C06_VEXIT_A=$?
if $VERIFY --trusted-key "$TMP/pubB" "$TMP/b06" >"$TMP/v06b.txt" 2>&1; then
    C06_VEXIT_B=0
else
    C06_VEXIT_B=$?
fi
SEEDHEX=$(tail -n 1 "$TMP/seedA")
if grep -rq "$SEEDHEX" "$TMP/b06"; then SEED_LEAK=LEAKED; else SEED_LEAK="absent from bundle"; fi

case_begin C06 "Real signer is wrong or replaced" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "The real bundle was signed with key A. Verified against A it reports a trusted signer; against an unrelated key B the same bundle is refused. Integrity, signature, and trust stay three separate statements." \
    "funes sign --bundle \$WORK/b06 --key \$WORK/seedA  &&  funes-verify --trusted-key \$WORK/pubB \$WORK/b06"
obs "sign exit status" "$C06_SIGN_EXIT"
obs "private seed in bundle" "$SEED_LEAK"
obs "verifier exit with matching key A" "$C06_VEXIT_A"
obs "verifier exit with unrelated key B" "$C06_VEXIT_B"
verifier_begin "funes-verify --trusted-key \$WORK/pubB \$WORK/b06" "$C06_VEXIT_B"
vlines_from "$TMP/v06b.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "Key control is demonstrated and trust is only ever asserted against a reviewer-supplied root." \
    "That the signed build actually ran correctly. A trusted signature is not an execution proof."

# ------------------------------- C07 real imported report differs from observation

cp -r "$TMP/b02" "$TMP/b07" 2>/dev/null
$FUNES capture --out "$TMP/b07x" --source "$TMP/work/main.c" \
    --artifact "$TMP/work/app7:target-executable" \
    -- gcc -std=c11 -O2 -o "$TMP/work/app7" "$TMP/work/main.c" >"$TMP/c07b.log" 2>&1
ART7=$(manifest_field "$TMP/b07x" artifact.0.sha256)
# The report is the real stdout of a real run of the captured artifact.
"$TMP/work/app7" --selftest >"$TMP/report7.txt" 2>&1
$FUNES import-test --bundle "$TMP/b07x" --artifact-sha256 "$ART7" \
    --report "$TMP/report7.txt" --name imported-selftest >"$TMP/c07i.log" 2>&1
C07_EXIT=$?
$VERIFY "$TMP/b07x" >"$TMP/v07.txt" 2>&1
C07_VEXIT=$?

case_begin C07 "Real imported report stays imported" VERIFIED_HOST_ONLY "VERIFIED HOST ONLY" \
    "A real report file was imported against a real artifact. Funes records it as IMPORTED_ONLY: text handed to the tool is never promoted to an execution the tool observed." \
    "funes import-test --bundle \$WORK/b07x --artifact-sha256 <artifact> --report \$WORK/report7.txt --name imported-selftest"
obs "import exit status" "$C07_EXIT"
obs "test origin" "$(manifest_field "$TMP/b07x" test.0.origin)"
obs "report digest recorded" "$(manifest_field "$TMP/b07x" test.0.report_sha256)"
obs "artifact association" "$ART7"
verifier_begin "funes-verify \$WORK/b07x" "$C07_VEXIT"
vlines_from "$TMP/v07.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
case_end "The imported report is bound to one artifact digest and labelled as imported, not observed." \
    "That the reported tests ever ran. Only the import itself was observed."

# ------------------------------------------------------ C08 / C09 QNX cases

if [ -n "${QNX_CASE_BUNDLE:-}" ]; then
    case_begin C08 "Supplied QNX build record" OBSERVED_BUILD "QNX BUILD CAPTURED" \
        "The supplied QNX host build record passed independent integrity verification. The target flag and qcc presence are recorded; toolchain authenticity and target execution remain separate claims." \
        "Build argv recorded in the bundle manifest (hex encoded)"
    obs "validated target selection" "$QNX_CASE_TARGET_FLAGS"
    obs "recorded build exit status" "$(manifest_field "$QNX_CASE_BUNDLE" build.exit_status)"
    obs "manifest SHA-256" "$(sha256sum "$QNX_CASE_BUNDLE/manifest.txt" | cut -d' ' -f1)"
    obs "artifact SHA-256" "$(manifest_field "$QNX_CASE_BUNDLE" artifact.0.sha256)"
    obs "artifact role" "$(manifest_field "$QNX_CASE_BUNDLE" artifact.0.role)"
    obs "recorded source commit" "$(manifest_field "$QNX_CASE_BUNDLE" source.git_head)"
    obs "recorded source dirty" "$(manifest_field "$QNX_CASE_BUNDLE" source.git_dirty)"
    obs "recorded QNX host presence" "$(manifest_field "$QNX_CASE_BUNDLE" qnx.host_present)"
    obs "recorded QNX target presence" "$(manifest_field "$QNX_CASE_BUNDLE" qnx.target_present)"
    verifier_begin "funes-verify <supplied bundle>" 0
    vlines_from "$TMP/qnx-verify.txt" '^(integrity_status|signature_status|signer_trust_status|artifact_status|test_observation_status|qnx_toolchain_status|error_code)='
    case_end "The supplied build record and artifact bytes are internally consistent." \
        "Compiler authenticity, QNX target execution, or software safety."
else
if [ "$QNX_STATUS" = "NOT_FOUND" ]; then
    C08_STATE=BLOCKED
    C08_LABEL=BLOCKED
    C08_SUMMARY="The real-SDP smoke runner exists and refuses to invent evidence. This host reports no QNX toolchain, so the case stays blocked rather than being filled with contract-test output."
else
    C08_STATE=NOT_RUN
    C08_LABEL="NOT RUN"
    C08_SUMMARY="A QNX toolchain is now reported by funes doctor, but no real SDP build has been captured yet. The case stays NOT_RUN until the smoke runner produces a bundle with explicit validated target flags."
fi

case_begin C08 "Real QNX build" "$C08_STATE" "$C08_LABEL" "$C08_SUMMARY" \
    "make qnx-smoke QNX_TARGET_FLAGS='-V<validated-target>'"
obs "funes doctor qnx_toolchain_status" "$QNX_STATUS"
obs "real QNX SDK runs on this host" "0"
obs "fake-qcc contract harness" "CONTRACT_TEST_ONLY (never QNX evidence)"
verifier_none
case_end "Nothing yet. This case is honestly waiting for a licensed SDP environment." \
    "Any QNX result whatsoever. Argument-formation contract tests are not QNX evidence."
fi

case_begin C09 "Real QNX or QEMU execution" NOT_RUN "NOT RUN" \
    "A QNX target or QEMU execution has not been recorded. A captured cross-build does not establish runtime behavior." \
    "Requires a supported QNX target or QEMU runtime"
obs "real QNX runtime runs" "0"
obs "depends on" "C08"
obs "test runtime tokens available today" "host"
verifier_none
case_end "Nothing yet. There is no target-execution path in the evidence model today." \
    "Any claim about behaviour on QNX hardware or QEMU."

printf '\n  ]\n}\n' >>"$OUT"

cp "$OUT" "$FINAL_OUT"
echo "gen_cases: wrote $FINAL_OUT"
