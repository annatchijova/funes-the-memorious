CC ?= gcc
CFLAGS ?= -std=c11 -Wall -Wextra -Werror -O2 -g
CPPFLAGS ?=

BIN = bin/funes bin/funes-verify

.PHONY: all clean test qnx-contract qnx-smoke cases

all: $(BIN)

bin/funes: src/funes.c src/sha256.c src/sha256.h src/json_min.c src/json_min.h
	mkdir -p bin
	$(CC) $(CPPFLAGS) $(CFLAGS) -o $@ src/funes.c src/sha256.c src/json_min.c -ldl

# The verifier must not link collector objects: it has its own SHA-256 and
# its own parser (see docs/spec/VERIFIER-SEMANTICS.md and ADR-001). It loads
# libsodium at runtime only to check Ed25519 signatures (Level 3).
bin/funes-verify: verifier/funes_verify.c verifier/sha256.c verifier/sha256.h
	mkdir -p bin
	$(CC) $(CPPFLAGS) $(CFLAGS) -o $@ verifier/funes_verify.c verifier/sha256.c -ldl

test: all
	sh tests/run_tests.sh

# Contract-only QNX harness. It uses an explicit fake qcc and never produces
# VERIFIED_REAL_QNX evidence; the real SDP remains required for Level 2.
qnx-contract: all
	sh tests/qnx_contract.sh

# Real-SDP smoke runner. It exits BLOCKED when the licensed SDK is unavailable
# and requires explicit target flags when it is present.
qnx-smoke: all
	sh scripts/qnx_smoke.sh

# Regenerate the UI's evidence cases from real executions. Every value in
# showcase/minimal/src/cases.json comes from a run performed by this target;
# the QNX cases are emitted from what `funes doctor` reports, never promoted
# from the contract harness.
cases: all
	sh scripts/gen_cases.sh

clean:
	rm -rf bin
