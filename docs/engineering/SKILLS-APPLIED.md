# Skills Applied

Record of the owner's local skills actually read during the founding session,
with observable effects on this repository. This file claims compliance only
where an effect can be pointed to. Language: English.

## Inspection method

- Listed `~/.codex/skills/` and `~/.agents/skills/`; read
  `~/.claude/CLAUDE.md` (engineering discipline guide) in full.
- Searched for an `anti-mvp` skill by filename and by content across the
  skill directories.

## Finding: no `anti-mvp` skill on disk

No file or directory named `anti-mvp` (or containing that string) exists in
`~/.codex/skills/`, `~/.agents/skills/`, or `~/.claude/` as of the founding
session. The mandatory anti-MVP requirement from the project proposal is
therefore applied as a principle, sourced from `~/.claude/CLAUDE.md` and the
skills below, and marked as a fallback rather than falsely attributed:

- No fake completion, placeholder core, or happy-path-only claims.
- README status statements must trace to observed commands or artifacts.
- A level is `DONE` only against its exit criteria (see `docs/ROADMAP.md`).

If the owner later installs an `anti-mvp` skill, this file must be updated
with its real path and its rules re-checked against the repository.

## Skills read and applied

| Skill | Path | Observable application |
|---|---|---|
| Engineering discipline (`CLAUDE.md`) | `~/.claude/CLAUDE.md` | Repo content in English; chat in Rioplatense Spanish; no emojis in the repo; no rebase/squash/force-push; verify git state before claiming it; evidence before synthesis |
| readme-architecture | `~/.codex/skills/readme-architecture/SKILL.md` | README ordered problem → mental model → observable behavior → differentiator → mechanism; `English · Español · Technical README` at the top; capability/evidence/interpretation kept distinct; exhaustive depth routed to `docs/architecture/ARCHITECTURE.md` instead of deleted; curated, annotated repo tree |
| deterministic-core | `~/.codex/skills/deterministic-core/SKILL.md` | Canonical typed versioned serialization and SHA-256 sealing as Level 1 invariants; determinism check (double-seal in fresh processes) required in Level 1 tests; no float in any sealed path |
| honest-degradation | `~/.codex/skills/honest-degradation/SKILL.md` | Execution taxonomy (`VERIFIED_REAL_QNX` / `VERIFIED_HOST_ONLY` / `CONTRACT_TEST_ONLY` / `NOT_RUN` / `FAILED`); Level 2 marked `BLOCKED`, never simulated; truncated logs must be flagged, never presented as complete |
| falsifiable-testing | `~/.codex/skills/falsifiable-testing/SKILL.md` | Roadmap requires failing builds/tests and mutation cases as first-class evidence; a test never seen red does not count |
| tamper-evident-audit-chain | `~/.codex/skills/tamper-evident-audit-chain/SKILL.md` | Verifier independence (stdlib-style, no collector logic); integrity vs. authenticity reported as distinct results; content hashes inside the sealed payload, not bare identifiers |
| claim-provenance-discipline | `~/.codex/skills/claim-provenance-discipline/SKILL.md` | Per-record origin labels (`OBSERVED`/`IMPORTED`/`ASSERTED`/`INFERRED`/`VERIFIED`) that must travel with the claim and never be promoted in transit |
| secure-by-construction | `~/.codex/skills/secure-by-construction/SKILL.md` | Threat model before file layout; argv-only subprocess execution; bundle treated as untrusted input with bounds checks; fail-closed verifier |
| git-discipline | `~/.codex/skills/git-discipline/SKILL.md` | Forward-only history; founding commit verified with `git status`/`git log` before being reported |
| language-selection | `~/.codex/skills/language-selection/SKILL.md` | Language compared on problem forces; owner directed C, and the comparison plus Go/QNX nuance are owed in ADR-001 rather than decided by habit |

## Skills consulted for the roadmap structure

`decision-record-discipline` (ADR format), `daubert-defensible-writing`
(sentence-level claim scoping in the README), and `non-overwhelming-ux`
(scanning/chunking discipline shared by README and roadmap) informed the
documents above. Their full texts were not re-read in this session; no
stronger compliance is claimed for them.

## Explicit non-compliance / gaps

- `anti-mvp` skill: not found on disk (see above). Fallback principles applied.
- At founding, ADR-001, the evidence-bundle spec, the threat model, and CI
  were still owed by Level 0. Subsequent commits closed those items; current
  status is maintained in `docs/ROADMAP.md` and `docs/STATUS.md`.

## Showcase frontend pass

| Skill | Observable application |
|---|---|
| `imagegen` | Generated the non-evidentiary evidence-capsule hero image, then converted it to an 88 KB WebP asset under `showcase/assets/images/`. |
| `frontend-component-boundaries`, `frontend-accessibility-by-construction`, and `resilient-ui-states` | The static UI isolates the mutation interaction and uses native buttons, focus-visible styles, and a skip link. |
| `frontend-performance-budgets` | The showcase has no framework, web-font, or third-party-script cost; its only above-the-fold image is WebP. |
| `cognitive-load-in-pitch-visuals` and `pitch-evidence-sequencing` | The page presents one journey: claim → observed evidence → mutation → precise failure → stated boundary. Generated media is labeled concept material, not evidence. |

## SIFT integration documentation pass

| Skill | Observable application |
|---|---|
| `claim-provenance-discipline` | `docs/QNX-SIFT-INTEGRATION.md` preserves the VM, commit, commands, bundle digest, artifact digest, epistemic boundary, and falsifier instead of promoting a cross-build into a runtime claim. |
| `decision-record-discipline` | The SIFT document records the failed package-cache installation path, the recovery decision, accepted limitations, and explicit revisit triggers for C08/C09. |
| `surgical-patcher` | Existing README, setup, roadmap, status, test-case, and skill records were changed through anchored patches with backups and `git diff --check`. |
| `honest-degradation` | At this earlier SIFT stage, host `BLOCKED`, VM build-captured, C08 handoff-pending, and C09 `NOT_RUN` were distinct states; no QNX execution was inferred from a cross-build. The later C08 handoff is recorded below. |

## Red-team round and remediation pass

| Skill | Observable application |
|---|---|
| `audit-before-patch` | Every reported finding was re-read against the live source before patching; stale or design-intended behavior was not changed. |
| `discriminating-proof` | Timeout, dangling-blob, malformed-field, oversized-seal, and invalid-JSON hypotheses were confirmed with runtime controls before remediation. |
| `invariant-hunting` | The fixes preserve the invariants that observed execution, blob relationships, and typed status fields survive serialization into verification. |
| `resource-exhaustion-review` | `SEAL.txt` receives a stat-first size bound before allocation; the timeout remains enforced after output pipes close. |
| `pipeline-trust` | The generator and QNX smoke runner now fail closed at subprocess boundaries and retain failure evidence instead of publishing or discarding it. |
| `falsifiable-testing` | Regression tests were added for the exact hostile inputs that previously passed; the pre-fix behavior was reproduced before implementation. |
| `git-discipline` | No history rewriting or force operations were used; final state was checked with `git status`, `git log`, and branch inspection. |

## December 2026 evidence-status reconciliation

| Skill | Observable application |
|---|---|
| `abductive-engineering` | Compared the stale host-wide `BLOCKED` claim with the SIFT build record, then checked the saved C08 output against the current verifier behavior. |
| `audit-before-patch` | Confirmed each stale status anchor in the live README, roadmap, status record, and historical translation before editing. |
| `honest-degradation` | Kept historical cross-builds, current-host SDK absence, stale C08 presentation, and unrun QNX target execution distinct. |
| `git-discipline` | Tagged the pre-session state and checked the working tree before reporting the documentation changes. |
