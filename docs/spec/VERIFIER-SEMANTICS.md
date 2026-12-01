# Verifier Semantics

Status: implemented by Level 1, Level 3, and Level 4 (`verifier/funes_verify.c`). Language: English.

## Independence contract

`funes-verify` is a separate C program. It shares no object code with the
collector: it has its own SHA-256 implementation and its own manifest parser.
It reads only the bundle and its command-line flags. It is read-only with
respect to the bundle, works fully offline, and never imports collector
business logic. The shared contract is `docs/spec/EVIDENCE-BUNDLE-v1.md`
alone.

## Result fields (never collapsed into one score)

Human output and `--json` output carry the same fields:

| Field | Values (v1) |
|---|---|
| `integrity_status` | `INTEGRITY_VALID`, `INTEGRITY_INVALID`, `NOT_CHECKED` |
| `signature_status` | `NOT_PRESENT`, `VALID`, `INVALID`, `UNVERIFIED` (libsodium unavailable), `NOT_CHECKED` (an earlier, unrelated check already failed the bundle before the signature phase ran — see below; this is distinct from `NOT_PRESENT`, which means the phase ran and genuinely found no `signatures/` directory) |
| `signer_trust_status` | `NOT_APPLICABLE` (no signature), `UNTRUSTED_SIGNER`, `TRUSTED_SIGNER` (matches the reviewer-supplied `--trusted-key`), `NOT_CHECKED` (same unreached-phase case as `signature_status` above) |
| `test_observation_status` | `OBSERVED` if at least one `OBSERVED` test record exists and integrity is valid; `IMPORTED_ONLY` if tests exist but all are `IMPORTED`; `NO_TEST_RECORD` otherwise |
| `artifact_status` | `ALL_PRESENT`, `MISSING`, `DIGEST_MISMATCH`, `NOT_CHECKED` |
| `qnx_toolchain_status` | `RECORDED_ABSENT_FLAGS` (manifest records neither flag), `RECORDED_HOST_TOOLCHAIN_FLAGS` (`qnx.host_present=1`, `qnx.target_present=0`: the shape a real `qcc` cross-build produces, since the collector pins `target_present` to 0 until a genuine target artifact is recorded), `RECORDED_PRESENT_FLAGS` (both flags set; reserved for that future target-recording path). All three report what the manifest records about `qcc` discovery and the QNX target flag; none is a QNX verification, and none authenticates the toolchain. |
| `limitations` | Fixed statements: integrity is not authenticity; authenticity would not prove execution; validity does not certify software safety |

There is no universal `SAFE`, `TRUSTED`, or numeric confidence output, at any
level. A bundle that is internally consistent but contains only an imported
test report verifies as integrity-valid with
`test_observation_status=IMPORTED_ONLY`. It must never be described as
verified execution.

Any hard failure (`BUNDLE_INVALID`, `DIGEST_MISMATCH`, `MISSING_ARTIFACT`,
`SEAL_MISMATCH`, `UNSUPPORTED_SCHEMA`, `RESOURCE_LIMIT_EXCEEDED`,
`MISSING_EXPECTED_TEST`) exits before the signature phase runs, so
`signature_status`/`signer_trust_status` report `NOT_CHECKED` rather than
`NOT_PRESENT`/`NOT_APPLICABLE` on those paths — a bundle that fails one of
those checks may still carry a perfectly valid signature the verifier never
got to; `NOT_PRESENT` is reserved for the case where the phase actually ran
and found no `signatures/` directory (Red Team Round 2, RT2-04).

## Error taxonomy and exit codes

| Exit | Code name | Meaning |
|---|---|---|
| 0 | (none) | `INTEGRITY_VALID` |
| 2 | `BUNDLE_INVALID` | Structural failure: bad header, duplicate/unknown key, malformed value, unexpected blob, traversal attempt, symlink blob |
| 3 | `DIGEST_MISMATCH` | A blob or the seal hashes differently than recorded (names the digest and role) |
| 4 | `MISSING_ARTIFACT` | A referenced blob file is absent |
| 5 | `UNSUPPORTED_SCHEMA` | `schema_version` is not `1` |
| 6 | `RESOURCE_LIMIT_EXCEEDED` | Manifest/blob/count limits exceeded |
| 7 | `SEAL_MISMATCH` | `SEAL.txt` does not commit to the manifest bytes |
| 8 | `SIGNATURE_INVALID` | Signature material incomplete/malformed, commits to a different manifest, or fails Ed25519 verification (integrity may still be valid and is reported as such) |
| 9 | `SIGNER_UNTRUSTED` | Signature is valid under the bundle's signer key, but that key does not match the supplied `--trusted-key` |
| 10 | `MISSING_EXPECTED_TEST` | A test name declared in `expected_test.<n>` (Level 4, v2) was never observed or imported; names the missing expected test |

Exit 1 is reserved for verifier usage/internal errors (unreadable bundle
directory, out of memory) and is never used for evidence findings, so scripts
can distinguish "the evidence failed" from "the tool failed". The first
failure encountered is reported with its key/digest context; diagnostics are
stable strings suitable for test assertions.

## Checks, in order

1. Bundle directory readable; `manifest.txt` present and within limits;
   `SEAL.txt` present, well-formed, and matching (`SEAL_MISMATCH`).
2. Header and `schema_version` (`UNSUPPORTED_SCHEMA` before deeper parsing; `2` as of Level 4, see `EVIDENCE-BUNDLE-v2.md`).
3. Strict line grammar, key sorting is not required of foreign bundles but
   duplicate/unknown/malformed keys are `BUNDLE_INVALID`; required keys
   present with in-range values; indexed keys contiguous.
4. Path safety: blob names are exactly 64 lowercase hex chars; every blob
   path stays inside `blobs/sha256/`; blobs are regular files, not symlinks
   (`lstat`); no manifest value is ever used as a filesystem path by the
   verifier.
5. Every referenced blob: existence (`MISSING_ARTIFACT`), size, and SHA-256
   recomputation over raw bytes (`DIGEST_MISMATCH`). Blob directory scanned
   for unreferenced files (`BUNDLE_INVALID`).
6. Cross-references: each artifact has a matching `artifact` blob; each test
   record's stdout/stderr (or imported report) blob exists; each test's
   `artifact_sha256` equals a recorded artifact digest, else
   `BUNDLE_INVALID` (mismatched association is a structural lie, reported as
   such, not as a pass).
7. Origin discipline: `build.origin` must be `OBSERVED`; test origins are
   reported, never promoted.
8. Host-vs-target and expected-test completeness (Level 4): every test
   record's `runtime` must be exactly `host` or `target`, else
   `BUNDLE_INVALID`; if `expected_test_count` is present, every declared
   expected name must match some test's `name.hex`, else
   `MISSING_EXPECTED_TEST`.

## What success does not mean

`INTEGRITY_VALID` means: these bytes match this manifest, and the manifest
matches its seal. It does not mean the build really happened on an honest
host, that the tests were adequate, that the software is safe, or that the
build is reproducible. Those boundaries are printed in every report.
