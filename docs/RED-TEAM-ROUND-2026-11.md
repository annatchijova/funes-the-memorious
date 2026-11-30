# Red-Team Round — November 2026

Status: fixes implemented and regression-tested on the host.

This round tested the live repository at commit 893d2b0 against the threat
model in [THREAT-MODEL.md](security/THREAT-MODEL.md). The adversary controls a
submitted evidence bundle, command arguments, and local environment values. The
adversary does not control a trusted reviewer key, the host kernel, or the
verifier binary.

## Method

The round used source review followed by runtime confirmation. Each finding was
tested with a negative control where practical. Existing controls were also
re-run before fixes: make test passed 142 checks and make qnx-contract passed 9
checks. After remediation, the host suite passed 156 checks and the QNX
contract suite passed 9 checks.
checks.

## Findings and remediation

| ID | Finding | Remediation |
|---|---|---|
| RT-07 | A command could close stdout/stderr and outlive --timeout-sec because the collector entered blocking waitpid() after the pipes closed. | run_capture() now polls child reaping and applies the deadline until the child and output pipes are both resolved. Timeout state is recorded as SIGKILL evidence. |
| RT-08 | SEAL.txt was read into memory without a size bound. | The verifier rejects seals larger than 4096 bytes before allocation. |
| RT-09 | Observed test stderr was recorded but its digest was not required to reference a blob. | Observed tests now require valid stdout and stderr digests, blob references, sizes, truncation flags, and typed execution metadata. |
| RT-10 | Imported reports could name an arbitrary digest without a corresponding blob. | Imported reports now require a valid digest and a declared blob reference. |
| RT-11 | Required numeric fields such as build.exit_status were not type-checked. | Build and observed-test status, signal, timing, size, and truncation fields now use canonical bounded integer validation. |
| RT-12 | gen_cases.sh could continue after critical commands failed and publish misleading cases. | The generator uses fail-closed shell behavior; intentionally failing cases capture their expected non-zero status explicitly. |
| RT-13 | qnx_smoke.sh deleted failure evidence from its temporary directory. | QNX evidence is retained by default under a unique repository-level path, or under QNX_BUNDLE_OUT when supplied. |
| RT-14 | JSON error output inserted dynamic details without escaping. | Verifier JSON output now uses a dedicated JSON string encoder. |

## Verification after fixes

The regression suite must cover:

- a command that closes both output streams before exceeding its timeout;
- oversized SEAL.txt;
- dangling observed stderr and imported report references;
- malformed numeric status fields;
- JSON parsing of a diagnostic containing a quote;
- failure retention in the QNX smoke runner;
- generator failure propagation without suppressing expected failing cases.

The fixes preserve the project's three-way distinction:

- INTEGRITY_VALID means the bundle is internally consistent;
- OBSERVED means the collector recorded an execution;
- IMPORTED_ONLY means a report was supplied, not executed by the collector.

None of these states proves software safety or target execution.

## Findings not treated as vulnerabilities

The round did not classify host-only imported evidence, unsigned bundles, or the
absence of a QNX target execution as verifier bypasses. Those are documented
limitations of the current trust model and remain explicitly surfaced.

