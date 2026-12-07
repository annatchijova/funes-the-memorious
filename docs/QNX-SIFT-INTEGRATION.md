# QNX SDP integration through SIFT

Status: `PARTIAL — real QNX builds captured; C08/UI integration complete; C09 pending`.
Language: English.

This document records the observed QNX work performed on 2026-11-30. It is
deliberately separate from the generic setup procedure in
[`QNX-SETUP.md`](QNX-SETUP.md), because that procedure was written before the
SDK became available.

## Scope and provenance

| Field | Observed value |
|---|---|
| Repository checkout | clean review clone at `main`, commit `f922d55b666cb279ce0240e0ad3215b0e4a13d6e` |
| QNX VM | VirtualBox VM named `vm`, guest hostname `siftworkstation` |
| Guest OS | Ubuntu 24.04.4 LTS, x86_64 |
| SSH path | `127.0.0.1:2222` forwarded to guest port `22` |
| Guest user | `sansforensics` |
| SDP environment | `/home/sansforensics/qnx800/qnxsdp-env.sh` |
| QNX host tools | `/home/sansforensics/qnx800/host/linux/x86_64` |
| QNX target tree | `/home/sansforensics/qnx800/target/qnx` |
| `qcc` | `/home/sansforensics/qnx800/host/linux/x86_64/usr/bin/qcc` |
| Host evidence roots | `/home/sansforensics/funes-evidence/qnx-redteam-f922d55`; `/home/sansforensics/funes-evidence/qnx-redteam-f922d55-aarch64` |

The source for the installation and VM observations is the maintainer's local
operator transcript `qnx-sift.md` on the Desktop. The transcript is not part of
the repository and must not be copied into it: it contains account and
licensing material that should remain private.

The repository remained clean on the host throughout this work. The original
checkout inside SIFT had an unrelated local change in
`showcase/minimal/src/cases.json`, so this validation used a separate clean
Git bundle clone named `funes-qnx-review`; no changes were pushed from the VM.

## Installation path and recovered failure

The first QNX Software Center baseline installation did not complete. The
installer failed during `CheckTrust` because a downloaded `.qpkg` was empty or
not a valid ZIP archive. The transcript recorded multiple zero-byte package
files. The recovery sequence was:

1. identify invalid zero-byte package files;
2. move them out of the active cache rather than deleting them;
3. activate the owner's QNX 8.0 education/development license in the VM;
4. move the damaged cache aside and rerun the baseline installation;
5. source `qnxsdp-env.sh` and verify `qcc` plus its supported target list.

The successful installation produced a roughly 3.6 GiB `qnx800` tree. No QNX
SDK material, credentials, license keys, or VM caches were copied into this
repository.

## Toolchain observation

After sourcing the environment, the VM reported:

```text
QNX_HOST=/home/sansforensics/qnx800/host/linux/x86_64
QNX_TARGET=/home/sansforensics/qnx800/target/qnx
/home/sansforensics/qnx800/host/linux/x86_64/usr/bin/qcc
```

`qcc -V` listed these relevant targets:

```text
12.2.0,gcc_ntox86_64       (default)
12.2.0,gcc_ntoaarch64le
```

The VM independently compiled a small C program for both target selections.
`file` identified the outputs as QNX ELF binaries: x86-64 and ARM aarch64,
both with the QNX loader `/usr/lib/ldqnx-64.so.2`. This proves that the
installed SDK can produce target binaries; it does not prove target execution.

## FUNES build evidence

FUNES itself was cloned into `~/funes-the-memorious` in SIFT and compiled with
the VM's ordinary Linux compiler. The checkout was clean and matched the host
commit. The real smoke runner was then executed twice:

| Target | Command | Result |
|---|---|---|
| x86-64 | `make qnx-smoke QNX_TARGET_FLAGS=-Vgcc_ntox86_64` | `BUILD_CAPTURED_AND_VERIFIED` |
| AArch64 | `make qnx-smoke QNX_TARGET_FLAGS=-Vgcc_ntoaarch64le` | `BUILD_CAPTURED_AND_VERIFIED` |

Both runs reported:

```text
capture exit_status=0 signaled=0
integrity_status=INTEGRITY_VALID
artifact_status=ALL_PRESENT
test_observation_status=NO_TEST_RECORD
```

Both runs used persistent output directories rather than the runner's temporary
directory. The bundles reported:

```text
target=x86_64
manifest sha256=da973964251004ab83867df2c6c640dfe756d974ddd8c1f09f8145a3ad4c011f
build.elapsed_ms=227
artifact.0.size=9208
artifact.0.sha256=189a539cb480a593a63d4aa391b78a55d49e7741c4e34c64a2de925bfbeabc7b

target=aarch64le
manifest sha256=a1e7cdc6cb973d8b2fa5eab74a4b1daf32e19dfb1958dfaa663a708e377c3e88
build.elapsed_ms=129
artifact.0.size=9456
artifact.0.sha256=f2befc67d1e39bbc40fe2fc9122f38eec075f4242d1752ca7694f3b038cba227

common:
build.exit_status=0
qnx.host_present=1
qnx.target_present=0
source.git_head=f922d55b666cb279ce0240e0ad3215b0e4a13d6e
source.git_dirty=0
```

The artifact was identified as a real x86-64 QNX ELF binary. The independent
verifier accepted the bundle. The bundle is evidence of a real QNX cross-build
captured by FUNES, not evidence that the binary ran on QNX.

## Status semantics and remaining boundary

The smoke runner intentionally checks `qnx.target_present=0`. In the
collector/verifier vocabulary, that field is not a claim that `qcc` failed;
it prevents a build capture from being mistaken for target execution.

This exposed a real defect, since fixed. The verifier derived its summary as
`(host_present && target_present) ? RECORDED_PRESENT_FLAGS :
RECORDED_ABSENT_FLAGS`. Because the collector pins `target_present` to 0
(RT4-02), `RECORDED_PRESENT_FLAGS` was unreachable for every bundle the
collector can produce, and `(1,0)` -- the only shape a genuine cross-build can
take -- collapsed into the same string as `(0,0)`. The field was therefore
constant across all real bundles: it could not distinguish a build that used a
real `qcc` from one made on a host with no QNX at all, which is exactly the
question it exists to answer. The retained SIFT bundle made this visible, with
the UI showing `recorded QNX host presence = 1` directly above
`RECORDED_ABSENT_FLAGS`.

The verifier now reports three distinct states: `RECORDED_ABSENT_FLAGS`
`(0,0)`, `RECORDED_HOST_TOOLCHAIN_FLAGS` `(1,0)`, and `RECORDED_PRESENT_FLAGS`
`(1,1)`, the last still reserved for a future target-recording path. All three
are exercised in `tests/run_tests.sh` against resealed bundles, and the fix was
confirmed against the pre-fix binary, which reports `RECORDED_ABSENT_FLAGS` for
the `(1,0)` shape. None of the three authenticates the toolchain. The bundle
format is unchanged, so the retained bundles remain valid as captured. The
published C08 record was regenerated on 2026-12-07 from the retained x86-64
bundle at `/home/sansforensics/funes-evidence/qnx-redteam-f922d55` and now
shows `RECORDED_HOST_TOOLCHAIN_FLAGS`, independently reverified before
regeneration.

An earlier case generation inside SIFT, before bundle handoff, recorded:

```text
qnxToolchainStatus=FOUND_ON_PATH_UNVERIFIED
C08=NOT_RUN
C09=NOT_RUN
```

The current generator consumed the retained x86-64 bundle and target selection.
The committed UI now shows its actual digest, source commit, build status, and
verifier output. The AArch64 bundle remains retained for independent review.

Current claims:

- `C08`: real QNX cross-build captured and independently verified in SIFT;
  the x86-64 record is displayed in the UI with its provenance.
- `C09`: `NOT_RUN`; no QNX target or QEMU execution has occurred.
- Software safety, coverage, authenticity, and target runtime behavior remain
  unclaimed.

## Decision and reopening conditions

The chosen integration boundary is an isolated supported Ubuntu VM reached by
SSH, rather than forcing the SDP onto the Linux Mint host. This keeps the
proprietary SDK and its license material outside the repository while allowing
FUNES to observe the real toolchain. The rejected shortcut is treating the
host's `qcc` absence or the contract fake as equivalent to a VM build; neither
would produce QNX evidence.

The following evidence would reopen or downgrade the current C08 claim:

- the retained bundle fails independent verification;
- the recorded command does not contain the validated target flag;
- the artifact is not identified as a QNX ELF binary;
- the bundle's source, command, artifact, or toolchain provenance cannot be
  reproduced from the SIFT checkout.

C08 is now represented in the UI from the retained x86-64 bundle. The generator
checks the verifier result, recorded QNX host presence, artifact role, build
status, and exact target selection in the command vector. These checks do not
authenticate the toolchain beyond the producer's recorded data. C09 may be
promoted only after a
separate target or QEMU run records the runtime command, target identity,
artifact association, output, and exit status. A successful cross-build alone
cannot satisfy that condition.

## Next integration steps

1. Consider a separate AArch64 case if both target records are useful in the UI.
2. Treat C09 as a separate experiment requiring a genuinely supported QNX
   target or QEMU image; do not infer it from the successful cross-build.
