# Build a QNX 8 binary and detect a one-byte change

**Goal.** Capture a QNX x86-64 cross-build on Linux. Check the evidence offline, then see how the verifier identifies an altered artifact. Allow a fresh working directory for every run.

**Before you start.** Use a Linux development host with Git, Make, a host C compiler, GNU coreutils and your licensed QNX SDP 8.0. Load the environment script supplied with your SDK. Run the following in Bash. Stop if a prerequisite or build fails.

~~~bash
git clone https://github.com/annatchijova/funes-the-memorious.git
cd funes-the-memorious
make
./bin/funes doctor
qcc -V
~~~

Confirm the installed compiler lists gcc_ntox86_64. From the same shell capture the example. The runner copies the source into a temporary build directory, records the compiler invocation and retains the evidence at the path you supply.

~~~bash
work=$(mktemp -d)
QNX_BUNDLE_OUT="$work/original" make qnx-smoke QNX_TARGET_FLAGS=-Vgcc_ntox86_64
./bin/funes-verify "$work/original"
~~~

Look for BUILD_CAPTURED_AND_VERIFIED in the runner output and INTEGRITY_VALID and ALL_PRESENT in the verifier output. NO_TEST_RECORD means this bundle records a build only. A target-runtime claim would require a separate execution record.

**Test the verifier.** Copy the bundle. Look up the artifact digest in the manifest, then replace the first byte of the copied ELF file with the ASCII character X. All commands below operate on the copy until the final check.

~~~bash
cp -R "$work/original" "$work/changed"
digest=$(sed -n 's/^artifact\.0\.sha256=//p' "$work/changed/manifest.txt")
[[ "$digest" =~ ^[0-9a-f]{64}$ ]] && printf X | dd of="$work/changed/blobs/sha256/$digest" bs=1 count=1 conv=notrunc status=none
./bin/funes-verify "$work/changed"
echo "$?"
./bin/funes-verify "$work/original"
~~~

The changed copy should produce DIGEST_MISMATCH, identify the artifact role, and exit with code 3. The original should still verify. This tests integrity against the retained record. Authenticating the producer requires a separate trust decision.

The [technical validation record](architecture/ARCHITECTURE.md#qnx-cross-build-integrity-check) identifies the tested revision and toolchain.
