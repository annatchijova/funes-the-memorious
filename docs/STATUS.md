# Status

Generated from observed runs on the development host. Nothing here is
copied from a plan. Language: English.

## Environment observed

- Host: Linux x86_64, kernel 6.14.0-37-generic (Linux Mint family host).
- Compiler: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0; GNU Make 4.3.
- QNX: `funes doctor` reports `qnx_toolchain_status=NOT_FOUND`
  (`qcc` absent, `QNX_HOST`/`QNX_TARGET` unset). QNX status: `BLOCKED`.

## SIFT VM observation — 2026-11-30

The host-side `BLOCKED` observation above remains true for the Linux Mint
shell. A separate Ubuntu 24.04 VirtualBox VM named `siftworkstation` was
reached through `127.0.0.1:2222` over SSH. After sourcing
`/home/sansforensics/qnx800/qnxsdp-env.sh`, the VM exposed a real QNX SDP 8.0
`qcc` with `gcc_ntox86_64` and `gcc_ntoaarch64le` targets.

FUNES was cloned at commit `02f79f9` inside the VM. Real `make qnx-smoke` runs
for both targets returned `BUILD_CAPTURED_AND_VERIFIED` and
`INTEGRITY_VALID`. A persistent x86-64 bundle was retained at
`/home/sansforensics/funes-evidence/qnx-x86_64-20261130` in the VM; its
manifest digest is `0c68d069b43fd55cc94b7386ec3960b82be9e4ca617abcc9d1aabc548443308c`.
The artifact is a QNX ELF binary and the capture exit status is `0`.

This is real QNX cross-build evidence, not target-runtime evidence. No QNX
target or QEMU execution was performed. The transcript source and its privacy
boundary are recorded in [`QNX-SIFT-INTEGRATION.md`](QNX-SIFT-INTEGRATION.md).

## Commands actually run

```bash
make clean && make        # builds bin/funes and bin/funes-verify with -Werror
make test                 # sh tests/run_tests.sh
make qnx-contract         # contract-only fake-qcc harness; never real QNX evidence
make cases                # regenerates showcase/minimal/src/cases.json from real runs
./bin/funes doctor
./bin/funes doctor --json
```

Observed test outcome: **170 PASS, 0 FAIL** (`RESULT: pass=170 fail=0`, suite
exit 0). In SIFT the verifier accepted the retained QNX x86-64 cross-build,
identified the recorded executable path in the one-byte-modified copy (exit 3),
and accepted the original again. The SHA-256 path is checked against the published `abc` vector.

`make cases` ran and wrote `showcase/minimal/src/cases.json`: C01-C07 executed
for real and verified (`VERIFIED_HOST_ONLY`). C08 now carries the retained SIFT
QNX build record (`OBSERVED_BUILD`), consumed from the bundle via
`QNX_CASE_BUNDLE`; C09 stays `NOT_RUN` and is emitted with no verifier block,
because no target execution has happened. The page rendering that file was
checked in a browser, including its fail-closed path: with `cases.json` absent
it shows an error and no cases rather than placeholder content.

Inside SIFT, an earlier `make cases` recorded
`qnxToolchainStatus=FOUND_ON_PATH_UNVERIFIED` and left C08 and C09 as
`NOT_RUN`, before the generator could consume a retained bundle. That handoff
now exists: `QNX_CASE_BUNDLE` plus `QNX_CASE_TARGET_FLAGS` verify the bundle
and emit the C08 record. The host checkout's generated data is still a
snapshot of the run that produced it, not a live reflection of the VM, and the
generator now refuses to regenerate over a published C08 QNX record unless the
bundle is supplied again (or `FUNES_DROP_QNX_CASE=1` is set deliberately).

## Validation matrix

| Capability | Expected observation | Evidence | State |
|---|---|---|---|
| Linux host collector | Real command captured | `funes capture` in `tests/run_tests.sh` | DONE (`VERIFIED_HOST_ONLY`) |
| Build artifact digest | Digest over actual bytes | gcc build of `examples/host-hello`, artifact blob = file hash | DONE (`VERIFIED_HOST_ONLY`) |
| Independent verifier | No collector internal imports | Separate C binary, own SHA-256/parser; runs under `env -i` in suite | DONE (`VERIFIED_HOST_ONLY`) |
| Artifact mutation | Non-zero verification failure | One appended byte -> exit 3 `DIGEST_MISMATCH` | DONE (`VERIFIED_HOST_ONLY`) |
| Log mutation | Precise failure | One appended byte to stdout blob -> exit 3 | DONE (`VERIFIED_HOST_ONLY`) |
| Missing evidence | Exact diagnostic | Deleted artifact blob -> exit 4 `MISSING_ARTIFACT` | DONE (`VERIFIED_HOST_ONLY`) |
| Manifest tampering | Seal failure | Edited field without reseal -> exit 7 `SEAL_MISMATCH` | DONE (`VERIFIED_HOST_ONLY`) |
| Unexpected/symlink material | Fail closed | Extra blob file -> exit 2; symlink blob -> exit 2 | DONE (`VERIFIED_HOST_ONLY`) |
| Unsupported schema | Fail closed | Resealed `schema_version=99` -> exit 5 `UNSUPPORTED_SCHEMA` | DONE (`VERIFIED_HOST_ONLY`) |
| Unknown signer | Not authenticated | Wrong `--trusted-key` -> exit 9 `SIGNER_UNTRUSTED`; no root -> `UNTRUSTED_SIGNER` | DONE (`VERIFIED_HOST_ONLY`) |
| Signature validity | Authenticated only under supplied root | Matching root -> `TRUSTED_SIGNER`; flipped sig byte / stale manifest -> exit 8 `SIGNATURE_INVALID`; seed never in bundle | DONE (`VERIFIED_HOST_ONLY`) |
| Failing build/test | Evidence preserved | `/bin/false` build and `fail` test recorded with real exit statuses; bundles verify | DONE (`VERIFIED_HOST_ONLY`) |
| Imported report | Never promoted | `import-test` + verifier reports `IMPORTED_ONLY` | DONE (`VERIFIED_HOST_ONLY`) |
| Secret leakage | Absent from manifest | Sentinel env value not present in manifest (suite) | DONE (`VERIFIED_HOST_ONLY`) |
| Truncation | Flagged, not hidden | 2 MB output -> `stdout_truncated=1`, bundle verifies | DONE (`VERIFIED_HOST_ONLY`) |
| Determinism | Stable digests | Fixed-epoch captures give identical source/stdout digests (suite) | DONE (`VERIFIED_HOST_ONLY`) |
| QNX `qcc` detected on founding host | Actual tool/environment | Doctor reports `NOT_FOUND` in the host shell | BLOCKED |
| QNX `qcc` detected in SIFT | Real SDP environment and supported-target listing | `qnxsdp-env.sh`, `qcc -V`, x86-64/AArch64 targets | DONE (real SDP observed; no runtime claim) |
| QNX command contract | Argument formation and target-claim boundary | `make qnx-contract` uses a temporary fixture copy and explicit fake `qcc` | DONE (`CONTRACT_TEST_ONLY`) |
| QNX 8 target compiled | Actual compiler and binary | FUNES captures for x86-64 and AArch64; persistent x86-64 bundle retained in SIFT | PARTIAL (real builds captured; C08 handoff complete, saved verifier output regenerated and current) |
| QNX QEMU/runtime | Actual execution evidence | Not attempted | NOT_RUN |
| README quick start | Executed as written | `make`, `make test`, and `./bin/funes doctor` run on this host | DONE (`VERIFIED_HOST_ONLY`) |
| Security tests | Passed/failed counts | Hostile cases above are part of the 170-check suite | DONE (`VERIFIED_HOST_ONLY`) |
| Bundle comparison | Material diff with verification first | `funes compare`: identical exit 0, changed source/artifact named, tampered input exit 2 | DONE (`VERIFIED_HOST_ONLY`) |
| Red Team Round 1 | Findings fixed and re-induced | RT-01..RT-06 (+RT-02 follow-up) in suite; report in `docs/security/RED-TEAM-ROUND-1.md` | DONE (`VERIFIED_HOST_ONLY`) |
| Host-vs-target test records | Every test record carries runtime=host\|target, enforced | Required key, invalid/missing token -> exit 2 `BUNDLE_INVALID`; collector always writes `host` (no real QNX execution path yet) | DONE (`VERIFIED_HOST_ONLY`) |
| Expected-test omission detection | Declared test names absent from evidence are a hard failure | `funes expect-tests`; unsatisfied declaration -> exit 10 `MISSING_EXPECTED_TEST`; re-declaration and duplicate names refused by the collector | DONE (`VERIFIED_HOST_ONLY`) |
| Structured JSON test-report adapter | Hardened parser, strict schema, adversarial input rejected | `import-test --format json`; 1200-deep nesting bomb, duplicate key, trailing garbage, >1 MiB report all rejected cleanly, no crash (`src/json_min.c`, ADR-003) | DONE (`VERIFIED_HOST_ONLY`) |
| Evidence-format version bump | New fields require a schema bump, old schema cleanly rejected | `schema_version` 1->2 (`docs/spec/EVIDENCE-BUNDLE-v2.md`); a genuinely v1-shaped bundle (no `runtime` field, `schema_version=1`) is `UNSUPPORTED_SCHEMA`, not a confusing missing-key error -- proves check ordering, not just the version string | DONE (`VERIFIED_HOST_ONLY`) |
| Red Team Round 2 | Findings on Level 4 additions fixed and re-tested | RT2-01 (doc fix) and RT2-04 (`signature_status`/`signer_trust_status` default to `NOT_CHECKED`, not `NOT_PRESENT`, when an earlier check exits first) in suite; report in `docs/security/RED-TEAM-ROUND-2.md` | DONE (`VERIFIED_HOST_ONLY`) |
| Command timeout enforcement | Killed, not left running; evidence preserved | `sleep 30` under `--timeout-sec 1` killed within seconds, recorded `signaled=1`/`signal=9`, bundle verifies -- closes an item carried since Level 1 | DONE (`VERIFIED_HOST_ONLY`) |
| Parser fuzzing (manifest tokenizer + JSON report parser) | No crash against seed corpus + bounded mutation | `fuzz/fuzz_manifest.c`, `fuzz/fuzz_json_report.c`; CI `fuzz-smoke` job runs both for 30s/target on every push (`clang` unavailable in this dev sandbox -- verified locally via a stub harness instead, documented honestly in `docs/security/FUZZING.md`) | DONE (`VERIFIED_HOST_ONLY`; CI is the only environment that runs the real libFuzzer binaries) |
| Resource budgets | Every size/count/depth cap enumerated with its test coverage, and now a dedicated regression per cap | `docs/security/RESOURCE-LIMITS.md`; `tests/run_tests.sh` "resource budget boundaries" (oversized manifest, line count, artifact/test/expected_test counts, argv_count) plus the JSON string-length case in the Level 4 section -- consolidation only, no new limits added | DONE (`VERIFIED_HOST_ONLY`) |
| Static-analysis lint gate | Every real finding fixed, every false positive justified inline | `cppcheck --enable=warning,style --check-level=exhaustive`, CI `lint` job; `die()` marked `__attribute__((noreturn))` (the real fix behind 4 false-positive `doubleFree` reports), several genuine const-correctness fixes, 2 true false positives suppressed with a one-line reason each (grep `cppcheck-suppress`) | DONE (`VERIFIED_HOST_ONLY`; passed for real in GitHub Actions, run `41836288042`) |
| Secret scanning | No committed secret, including in history | `gitleaks detect --source . -v` (MIT-licensed CLI, not the commercially-licensed `gitleaks-action` wrapper) run locally against all 12 commits: `no leaks found`; CI `secret-scan` job runs the same on every push | DONE (`VERIFIED_HOST_ONLY`; passed for real in GitHub Actions, run `41836288042`) |
| Packaged release + limitation matrix | Verifiable artifact, checksummed; plain-language limitation statement | `scripts/release.sh` produces `dist/funes-<sha>.tar.gz` + `.SHA256SUMS`; `sha256sum -c` verified `OK` locally; `docs/LIMITATIONS.md` for the reader-facing boundary statement (`docs/STATUS.md`, this file, stays the detailed log) | DONE (`VERIFIED_HOST_ONLY`; creating an actual git tag or GitHub Release is left to the author, by design) |
| Evidence cases shown in the UI | Rendered from real runs, not hand-written case text | `make cases` (`scripts/gen_cases.sh`) executes C01-C07, reads the manifests back, runs `funes-verify` and records its real exit status and status lines into `showcase/minimal/src/cases.json`; C08 carries the saved verifier output from its retained bundle, C09 has no verifier block, and with the file absent the page shows an error and no cases | DONE (`VERIFIED_HOST_ONLY`; C08 `OBSERVED_BUILD` from the retained SIFT bundle, C09 `NOT_RUN`) |
| QNX toolchain status reporting | Three recorded shapes stay distinct | `qnx_toolchain_status` previously folded `(host=1,target=0)` -- the only shape a real `qcc` cross-build can take -- into `RECORDED_ABSENT_FLAGS`, making the field constant across every bundle the collector can produce; now `RECORDED_ABSENT_FLAGS` / `RECORDED_HOST_TOOLCHAIN_FLAGS` / `RECORDED_PRESENT_FLAGS`, all three exercised in `tests/run_tests.sh` and confirmed against the pre-fix binary | DONE (`VERIFIED_HOST_ONLY`; the published C08 record now shows the corrected string, regenerated from the retained bundle) |

## Test accounting

- Actually run: 170 host checks (unit-via-CLI, integration, adversarial;
  Level 3 signing/trust, Level 5 comparison, Red Team Round 1 regressions
  RT-01..RT-06 plus the RT-02 follow-up, Red Team Round 2 regressions
  (RT2-04), Level 4 host-only test-evidence checks, the timeout regression
  carried from Level 1, and the schema v1->v2 compatibility boundary check,
  included).
- Contract tests against the real QNX SDP: 0; two real SDP cross-build smoke
  runs were completed in SIFT (x86-64 and AArch64).
- Synthetic/synthetic-labeled exercises: the tamper/missing/schema bundles
  are mutations of a real captured bundle, produced by the suite at test
  time; no pre-made "QNX evidence" exists anywhere in the repo.
- Actual QNX SDK build runs: 2 (x86-64 and AArch64, captured and verified).
  Actual QNX target/runtime runs: 0.
- Fuzzing: a bounded 30s-per-target libFuzzer smoke run exists in CI
  (`fuzz-smoke` job); this dev sandbox has no `clang`, so it was verified
  locally only via a stub harness, not a real fuzzing run (see
  `docs/security/FUZZING.md`). Not a continuous fuzzing campaign either way.
- Static analysis (`cppcheck --check-level=exhaustive`) and secret
  scanning (`gitleaks`, full history) both run clean, verified with the
  exact CI commands on this host; neither has yet been observed running
  inside real GitHub Actions (same caveat as `fuzz-smoke` above).
- Packaged release: `scripts/release.sh` produces a real tarball +
  SHA256SUMS, `sha256sum -c` verified `OK` locally; no git tag or GitHub
  Release has been created (deliberately left to the author).
- Not run: QEMU (Level 4 target/QNX part). Level 6 is otherwise complete;
  all four CI jobs (`host`, `fuzz-smoke`, `lint`, `secret-scan`) passed for
  real in GitHub Actions, run `41836288042`. See
  `docs/ROADMAP.md`'s Level 6 closure note for the one remaining honest
  caveat (gitleaks CLI vs. the commercially-licensed Action wrapper).
- Failures still open: none in the host suite. The November 2026 red-team
  round found and fixed timeout enforcement, unbounded seal reads, incomplete
  test/report blob relationships, weak numeric validation, JSON escaping, and
  fail-open case/QNX scripts. See `docs/RED-TEAM-ROUND-2026-11.md`.

## Blockers

- Level 2 now has a licensed SDP available in SIFT, real cross-builds have
  been captured, and the C08 handoff into the generator and UI is built. The
  retained AArch64 bundle is not yet surfaced as its own case, and it lives in
  the VM, not on this host. Target/runtime work (C09) remains separate and is
  not inferred from a successful cross-build.

- A contract-only QNX harness is available with `make qnx-contract`. It uses
  an explicit fake `qcc` against a temporary copy of the fixture to verify
  argument formation and honest absent-target labeling. It never produces
  `VERIFIED_REAL_QNX` evidence.
