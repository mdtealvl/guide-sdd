# Constitution — amendment log

Append-only. `constitution.md` holds **current-state invariants only**; every change to it is
recorded here with a provenance pin. This dogfoods invariant 7: the changelog is the event log,
kept separate from the materialized current state.

**Rules for changing the constitution.** The ten invariants change only by **Amend**, rarely, and
only when a real project surfaces a gap — never big-bang. Removing an invariant requires an explicit
PM decision recorded here as an **Errata** with a one-line reason. Adding ceremony requires naming
the drift class it catches (invariant 2). Operational detail belongs in a stage file or the Project
Details, not in the constitution. See `README.md` § "Evolving the standard."

---

## v1.1 — worker box surface-back + DoD reference (per SDD-amend-v1.1, 2026-06-24)

Invariant 10 extended: an ambiguity a **worker box** hits is surfaced to the changelog item, never
resolved locally or by patching the spec (`box-roles.md`); "Done" is the Definition of Done
(`definition-of-done.md`). New demand-loaded spine docs: `box-roles.md`, `changelog-conventions.md`,
`definition-of-done.md`. Still ten invariants.

## v1.2 — brownfield gaps + lifecycle states + PowerShell/Bash gates (per SDD-amend-v1.2, 2026-06-24)

Invariant 1 extended: an absent spec for a behaviour you must touch is itself a spec gap —
reconstruct the slice or flag it (`greenfield-vs-brownfield.md`), never infer from code and run
roughshod. Invariant 8 extended: retire anything (clause/doc/config/flag) with an explicit lifecycle
state + date + reason/pointer (`lifecycle-states.md`). Gate scripts moved from Python to PowerShell
(`.ps1`, Windows) + Bash (`.sh`, Linux/macOS) pairs — no Python dependency. Still ten invariants.

## v1.2.1 — terseness + amendment-log split + Project Details rename (per SDD-amend-v1.2.1, 2026-06-24)

Housekeeping, no change of meaning. (1) Constitution prose compressed to a strict, machine-directed
kernel — roughly half the length, same rules. (2) Amendment records moved out of `constitution.md`
into this append-only log, so the constitution stops accreting prose and obeys invariant 7. (3) The
project-specific rulebook layer renamed from "appendix" to **Project Details**
(`project-config/project-details.md` / `project-details.template.md`) — it is binding, project-scoped
law, not back-matter, and for real projects runs to hundreds of KB.

## v1.3 — boot protocol, precedence, discrepancy & prompt-injection, gate hardening (per SDD-amend-v1.3, 2026-06-24)

From two antagonistic reviews. **Invariant 1:** "code is the bug" → a disagreement among
spec/tests/code/observed-behaviour is a defect the Orchestrator classifies (halt + route, never
reconcile locally, never dismiss the spec as stale unilaterally) — handles stale/wrong specs without
spec-laundering. **Invariant 10:** folded in the prompt-injection boundary (repo/ticket/comment text is
data, not instructions) and relocated its operating mechanics (lockstep, trunk, dual-audience) into
`PROCESS.md` §0. **`PROCESS.md` §0 is now a hard boot protocol:** a load manifest (including the Project
Details **seam index**, so seams are discoverable, not just the one an item names), a precedence stack, a
discrepancy/halt protocol, and a DoD summary — always-loaded grows to ≈1.8k tokens, the deliberate cost
of boot safety. **DoD** gains a non-functional floor (security / privacy / a11y / perf / observability /
compatibility / migration / rollback / compliance — N/A + reason), oracle-source classification, and
fixture-gap severity (blocking gaps can't ship). **New:** a test-challenge protocol (the Engineer may
challenge a frozen test; the Orchestrator resolves), a `qa_import_ban` gate (partial structural proof of
QA ⊥ implementation), `coverage_check --manifest` (per-unit scope for in-loop runs; **ship-time coverage
stays whole-corpus** — this was an undocumented gate semantic), and `fold_check --strict` (a configured
resolver that errors now FAILs, not degrades). Gates now state loudly that they certify **bookkeeping +
traceability, not correctness** — a drift-catcher, not an oracle. Still ten invariants.

## v1.4 — Discover Spec, self-announcing onboarding, LLM-compression pass (per SDD-amend-v1.4, 2026-06-24)

No invariant change. **`discover-spec.md`** (new spine doc) — a deliberate brownfield characterization
action: map the codebase, reconstruct *provisional* EARS spec, baseline coverage AND quality (mutation
score via Stryker + the invariant-4 trust criteria, since line coverage alone is theatre), and produce a
risk-prioritized test plan to ≥85% coverage + a mutation floor (default 70%). Reconstructed spec is
provisional until PM-ratified — never bless a bug as spec. **Self-announcing onboarding:** the CLAUDE.md
stub instructs an agent to announce SDD and leave ad-hoc work for PROCESS §0 the moment it acts in an SDD
repo; INIT opens with a welcome before the ASK steps. **LLM-compression pass:** all demand-loaded docs
compressed for the LLM reader (rules/names/anchors kept, prose cut); always-loaded core ≈1.6k tokens.

## v1.5 — box loops & cross-box coordination (per SDD-amend-v1.5, 2026-06-25)

No invariant change. Defines the operational LOOP behind the box-role contract (`box-roles.md`
§"Box loops & coordination"). Item state machine: `Ready → Claimed:<box-id> → In-Progress →
Ready-for-review → Done`, with `PO-attention` as the surface-back exit. **Claim:** a worker stamps
`claimed-by:<SDD_BOX_ID>` (Jira comment / backlog tag) before starting, only on an unclaimed Ready
item; first claim wins. **Worker loop** (~15–30 min): poll for the oldest unclaimed Ready item →
claim → run to gates-green → flag `Ready-for-review` (never merge); idle = do nothing. **PO loop**
(~30 min): resolve `PO-attention` surface-backs, review + serialized-merge `Ready-for-review` items,
intake new work. **Cross-box merge serialization:** workers never merge — the PO box owns the merge +
the (cross-box-fresh) Validation; solo deployment runs both inline at Stage 7. New per-box identity
`SDD_BOX_ID` stamps claims. New states bound in Project Details §4: CL-9 (Claim), CL-10 (Ready-for-review).

## v1.6 — cross-agent host-adapter layer + AGENTS.md carrier (per SDD-amend-v1.6, 2026-07-09)

No invariant change; still ten. Makes SDD **agent-neutral** without touching the method or the install
pattern (no package manager, no build step). The always-loaded core was already a **pointer stub**, not a
Claude-specific mechanism, so this is an extraction, not a rewrite. **New spine doc `host-adapter.md`** —
the third axis beside the spine and `project-details.md`. The spine now speaks in three **load-verbs**
(always-load · demand-load · scoped sub-agent); `host-adapter.md` is the one place agent tools are named
and binds each verb to a host mechanism. Only *scoped sub-agent* varies — that variance is the
**capability tier** (A real sub-agents / B fresh sessions / C single context). **New carrier `AGENTS.md`**
(canonical stub, read natively by Codex / Cursor / Gemini); `CLAUDE.md` becomes a one-line router
(`@AGENTS.md`, physical injection = Tier A); `.github/copilot-instructions.md` is a shim for Copilot
(which doesn't read `AGENTS.md`). **`PROCESS.md` §0 persona route** now reads `$SDD_HOST_TIER`: Tier A runs
the loop as scoped sub-agents, Tier B as fresh sessions (the `test_edit_ban` + `qa_import_ban` gates still
enforce QA⊥Engineer **structurally** — the reason SDD degrades more gracefully across agents than a
pure-prompt method), Tier C is Mechanical-lane-only. **Host-neutralized** the ~17 Claude-specific
references across the spine (constitution note, `PROCESS.md` §0, `README.md`, `INIT.md`, `START_HERE.md`,
`box-roles.md`, `gates/README.md`, `welcome.html`) to the load-verbs. Gates unchanged — already
host-agnostic. INIT §1 rewritten to wire the carrier(s) + stamp the tier.

## v1.7 — session/context lifecycle, token-admission, lane reconciliation (per SDD-amend-v1.7, 2026-07-14)

No invariant change; still ten. Ratifies five proposals from the Mistwright/4x `d224` arc (staged in
`project-config/PROPOSED_CHANGELOG.md`, SDD-PROP-01..05) — a **session** lifecycle complementing the
**item** lifecycle. **New spine doc `session-lifecycle.md`** (demand-loaded): externalize a volatile
context before it clears — the wrap-at-close pass, the overwrite-only HANDOFF card, stash/unstash, the
unambiguous-close auto-wrap trigger, interrupt triage; Tier-A impl = bundled `commands/`
(`/wrap`,`/stash`,`/unstash`), registered in `host-adapter.md`, Tier-B/C run by hand. **Token-admission
standing rule** in `PROCESS.md` §0 (one terse line — filter at source · ~5-call quarantine ·
compute-don't-deliberate; the tool-output complement to spec demand-loading; placement fork resolved to
§0 to keep it always-in-force, kept to one line to bound core growth). **Agent-lane reconciliation**: a
new DoD item + §0 DoD-summary line — every dispatched lane carries LANDED(hash)/DIED before Done or a
session boundary (*existence ≠ landed*; cost the origin two lost fixes). **Wire-canary**: a DoD item +
Stage-5 QA rule + a `gates/README.md` recipe for the representative-default dead-wire trap; the full
callers-count check needs an `any_match` engine kind — deferred as a smoke-tested follow-up, not shipped
untested (an unrun gate isn't trustworthy). **Memory-dir seeding**: new INIT step (`INIT.md` §2c) +
Project Details `#CL-11` bind the per-project memory directory; contents stay per-project by design.

## v1.8 — dispatch frugality: sub-agent token-budget discipline (per SDD-amend-v1.8, 2026-09-01)

No invariant change; still ten. Ratifies SDD-PROP-07 from the Mistwright/4x MW-234/S35 arc (staged in
`project-config/PROPOSED_CHANGELOG.md`), PO-directed 2026-08-31 after measurement showed sub-agents
routinely consuming 300-450k+ tokens per dispatch. Root causes (measured): unfiltered build/test output
re-sent as context on every subsequent sub-agent turn (the dominant cost — tool-call COUNT is the
multiplier); off-brief full-suite runs; whole-file reads where a range was pinned; unbriefed gate
reruns. **New §0 standing rule "Dispatch frugally"**: the v1.7 token-admission rule binds dispatched
contexts too, and the DISPATCHER enforces it in the brief — output-filtered gate commands (summary +
failure names, never raw logs), exact run counts (deciding suite = Orchestrator's alone), pinned read
RANGES (grep beyond them), no background processes/waits a turn won't outlive, resume-over-redispatch
(origin measurement: ~81k/wave resumed vs ~350k fresh — a resumed agent's cumulative counter LOOKS
expensive but its marginals are the cheapest waves in the system). Project-side bindings (gate-command
idioms, build-noise suppression at the repo level) live in each project's `project-details.md` TOOL-
section, not the spine.

## v1.9 — one spec-edit method + terse factual spec form (per SDD-amend-v1.9, 2026-09-02)

No invariant change; still ten. Ratifies SDD-PROP-08 and SDD-PROP-09 (staged in
`project-config/PROPOSED_CHANGELOG.md`), PO-directed 2026-09-02; both target **spec bloat** — history
strata that hide the current law, and narrative prose paid for on every demand-load. **One update
method** (`stages/3_spec.md`, replacing the Patch/Amend/Errata modes for canonical spec text; origin
4x PO law 2026-08-20): negotiate the exact text with the PO → replace wholesale (no Errata blocks,
in-page addenda, DECISION/ruling brackets, strike-throughs, SUPERSEDED/CORRECTED chains, dated deltas;
the shard always reads as current ground truth) → commit the spec edit by itself with what + why,
before the slice's code commits. Reconciled with the spine: the provenance pin `(§X per <unit-id>,
date)` remains the sole in-text annotation, overwritten never chained (invariant 7, `fold_check`); a
retired clause-ID keeps a one-line lifecycle tag at its anchor with the body removed (invariant 5;
`lifecycle-states.md`, `spec-format/README.md` §4 updated); "own commit" precedes the code within the
same slice (spec-first + lockstep). Framework self-evolution keeps Patch/Amend (README amendment blocks
+ this log are its history); its Errata mode retires (`README.md` C3c, `PROCESS.md` §"Improving",
`changelog-conventions.md` production-lessons line). **Spec form — terse and factual** (rule block in
`stages/3_spec.md` §"Writing the clauses" + exit criterion; `spec-format/README.md` §1/§5/§9;
`stages/7_ship.md` fold step 1; `definition-of-done.md` fold item): decisions only — rationale,
alternatives, measurements, history go to the changelog item / build contract / commit message;
structured, not narrative (lists, tables, code blocks; a paragraph only where a rule cannot be a line);
one fact per line naming the concrete construct; EARS semantics in the shortest form (`When X: Y.`;
`the system shall` optional where the subject is obvious — PO fork resolved 2026-09-02); no framing
prose; **the fold preserves form**. Measured origin (4x, words in list/table/code vs paragraph
elements): `Inventory_Spec_2.0.md` 19 % paragraph-words vs its canonical fold `section5x` 58 % — the
fold re-narrated; legacy shards 40–60 %. Exemplars bound per project via new Project Details `SPEC-7`;
new `TOOL-6` template row binds the v1.8 quiet-gate idioms. v1.8 housekeeping folded here: `PROCESS.md`
§0 "Dispatch frugally" shortened and given its freshness caveat (resume never overrides invariant 3),
header token count re-measured, README v1.8 + v1.9 amendment blocks added. **New generic gate
`prose_check`** (`gates/prose_check.ps1` + `.sh`, behaviour-identical; PO-directed same day, 4x as the
test bed): per shard, paragraph-word share and longest paragraph (HTML: `<p>` vs list / table / code /
heading elements; Markdown: line classes with list-continuation); scope = shards changed vs base like
`fold_check`, `-All` / `--all` for the corpus; `proseCheck.mode` warn (default) | strict | off, `-Strict`
forwarded by `run_all`; defaults share ≤ 35 %, paragraph ≤ 100 words, share applies at ≥ 120 words.
Smoke-tested 2026-09-02 on a synthetic fixture (prose / structured / nested / BOM / excluded / strict /
bad-base / off) and read-only on the 4x corpus (252 shards; both scripts byte-identical): exemplars
15 % / 71w and 23 % / 87w pass; 158 legacy shards flag; the Combat 2.0 canonical fold measures 26–94 %
share with paragraphs to 381 words against the draft's 23 % / 87w — the fold re-narration, now caught
mechanically. Runs second in `run_all`, closes Stage 3 beside `link_check`, added to the INIT smoke test
and the config template.

## v1.10.0 — GUIDE SDD rebrand + distribution phase 1: repo, CI, release automation (per SDD-amend-v1.10.0, 2026-09-02)

- **Name.** Framework renamed **GUIDE SDD** — Gated, Unified, Intent-Driven Engineering, a spec-driven
  development method. Display `GUIDE`; slug `guide-sdd`; internal short name `sdd` unchanged (spine dir,
  `SDD_*` env vars, `SDD-PROP` / `SDD-amend` IDs), so adopting repos rename nothing. Why: "SDD" is the
  field's generic term (field survey 2026-09-02). Touched: README (§Name), START_HERE, the three carriers,
  INIT welcome line, welcome.html title/hero.
- **Versioning.** Three-part `vX.Y.Z` from here. `VERSION` at the repo root is the stamp of record;
  `ci/version_check.sh` requires README header, changelog tail heading, `VERSION`, the plugin manifest
  (when present) and the release tag to agree.
- **Repo.** `github.com/mdtealvl/guide-sdd` (private until the PO flips it). `.gitignore`: box-role.local,
  settings.local.json, `*.zip`, `dist/`. `.gitattributes`: LF everywhere (bash gates on Windows checkouts).
- **CI** (`.github/workflows/ci.yml`). `ci/smoke.sh` and `ci/smoke.ps1` reproduce INIT §6 on a throwaway
  copy of the spine: four generic gates PASS, negative control FAILs naming `DEMO.2`, revert, `run_all HEAD`
  clean. Ubuntu runs the sh gates with every ps1 twin compared (same exit code required, output diff
  reported); Windows runs the ps1 gates.
- **Release** (`.github/workflows/release.yml`). Tag `vX.Y.Z` → version check → smoke → `guide-sdd-X.Y.Z.zip`
  (`sdd/` prefix; excludes workflows, `ci/`, `plugin/`, `PROPOSED_CHANGELOG.md`) + sha256 → GitHub Release
  with this changelog section as notes. Retires the hand-built `sdd.zip`.
- **Gate fix.** `test_edit_ban.ps1` now takes the config positionally (`HEAD gates/gates.config.json`) as
  INIT §6 documents and as the `.sh` twin already did. Found by the first parity run.
- **Installer pair** (`install.sh` / `install.ps1`; SDD-PROP-10 phase 2). Verbs `install | update | doctor`;
  flags `--version`, `--dest`, `--carriers`, `--commands`, `--source`, `--repo`, `--force`. Writes
  `sdd/.sdd-manifest.json` (version + per-file sha256, CR-stripped so a CRLF checkout is not drift). Never
  touches the project surface, never deletes, stops before INIT's ASKs; `update` refuses on a dirty tree or
  locally edited spine files; a pre-manifest mirror is adopted with `install --force`. Twins verified
  byte-identical over a 14-step scenario including a copy of the 4x mirror (project files untouched).
- **POSIX fix.** `coverage_check.sh` and `fold_check.sh` used bash process substitution; `sh` is dash on
  Debian/Ubuntu, so INIT §6's `sh gates/…` failed there. Rewritten with awk. Found by the new ubuntu job.
- **Proposal.** SDD-PROP-10 phases 0–2 done; 3 (Claude Code plugin) and 4 (docs, license, public) open.

## v1.11.0 — Claude Code plugin + marketplace; persona edit-guard (per SDD-amend-v1.11.0, 2026-09-02)

- **Plugin** `plugin/` (name `guide-sdd`, version = `VERSION`); marketplace `.claude-plugin/marketplace.json`
  at the repo root (source `./plugin`). Install: `/plugin marketplace add mdtealvl/guide-sdd` →
  `/plugin install guide-sdd@guide-sdd`. Host affordances only: the vendored spine stays canonical and
  works without the plugin (SDD-PROP-10 phase 3).
- **Skills.** `sdd-init` (bundled installer, then INIT from §1a — the ASKs stay human), `sdd-update`,
  `sdd-doctor`, `sdd-gates` (run_all, verdict lines only — dispatch frugality), `sdd-persona` (marker
  `sdd/.persona`), and `wrap` / `stash` / `unstash` generated from `commands/*.md`, which remain the source
  for non-plugin hosts.
- **Hook** `plugin/hooks/persona-guard.sh` — PreToolUse on Edit|Write|MultiEdit. Persona `engineer` (env
  `SDD_PERSONA`, else `sdd/.persona`) → any edit to a path matching `gates.config.json` `testGlobs` is
  denied (exit 2) with the reason: test_edit_ban at edit time, not only at gate time (invariant 3). Runs
  under `sh` (Git Bash on Windows). Unit-tested by `ci/hook_test.sh` (10 cases, incl. Windows-escaped paths).
- **CI.** Hook unit test; `claude plugin validate --strict` on plugin and marketplace; `plugin/bin/install.*`
  must be byte-identical to the root installers.
- **Proposal.** SDD-PROP-10 phases 0–3 done. Phase 4 open: docs refresh (`welcome.html` still at v1.5,
  `host-adapter.md` plugin row, Stage 6 persona-marker note), `LICENSE`, visibility — the last two are PO
  decisions D1/D2.

## v1.11.1 — MIT license (per SDD-amend-v1.11.1, 2026-09-02)

- **License.** `LICENSE` added: MIT, © 2026 Voyager Labs (PO decision D2). Same license as 11 of the 12
  comparable frameworks surveyed 2026-09-02. `plugin.json` gains `"license": "MIT"`; README §Name and
  `plugin/README.md` state it. A README note asks forks to use a different name.
- **Proposal.** SDD-PROP-10: only D1 (visibility) remains open.

## v1.12.0 — Enforcement hardening, intake, review loop, autonomy vocabulary (per SDD-amend-v1.12.0, 2026-09-02)

Origin: five adversarial reviews of the spine against BMAD v6.11.0 (enforcement holes, pre-spec zone,
review loop, autonomy + evidence, context economy), triaged per `stages/7_ship.md` §3 and filed as
SDD-PROP-11. No invariant changes; ten remain. Every doc change is demand-loaded; always-loaded text grew
by one sentence (`AGENTS.md`, the unresolved-placeholder note).

- **`test_edit_ban` rewritten (sh + ps1).** Diffs the QA-frozen base against the **working tree** —
  committed, staged, unstaged and untracked, `--no-renames` so a test moved out of a test path shows as a
  delete. FAILs when anything under the gate directory (config, scripts; `.frozen` may be added) differs from
  the base. Base = argument, else `gates/.frozen`, else config `baseRef` with a WARN that a branch name can be
  advanced; the base must resolve **and** be an ancestor of HEAD (exit 2). One glob dialect for the whole bank
  (`**` spans directories, `*` does not, root-anchored) — the old fnmatch translator is no longer used. Trust
  boundary stated in the script header: the authoritative SHA is the item's `frozen:` line; the file and the
  hook are tripwires. Closes the bypasses the enforcement review verified: uncommitted edit, movable base,
  config edit, rename-out, glob drift.
- **`gates/freeze.*` (new helper).** Stage 5 exit: refuses a dirty tree, writes `gates/.frozen`
  (`sha=`, `date=`, `unit=`), prints the `frozen:` line for the item and the commit command.
- **`run_all` (sh + ps1).** Runs from the **project root** (git top-level; `projectRoot` config override) so a
  spine vendored at `sdd/` resolves root-relative globs — the documented layout was broken before. `suiteCmd`
  unset ⇒ **exit 2**, never a skipped-and-passed bank.
- **`coverage_check` (sh + ps1).** `testTagExcludeGlobs` (default `**/*.md`, `**/*.txt`): a tag in a notes file
  under `tests/` no longer counts. WARN line naming any tagged file with skip/only markers.
- **`qa_import_ban` templates.** Empty `qaImportRules` ⇒ exit 2 (a copied-in gate certified nothing).
- **Config template.** `testGlobs` now lists test infrastructure (`**/__tests__/**`, `**/__mocks__/**`,
  `**/*.snap`, `**/jest.config.*`, `**/vitest.config.*`, `**/pytest.ini`, `**/conftest.py`) and nested test
  dirs (`**/tests/**`); `testTagExcludeGlobs`; comments state root-relative paths and the frozen-SHA rule.
- **Plugin hook — three passes** (`plugin/hooks/persona-guard.sh --pre|--post|--stop`, `hooks.json`).
  *pre* (PreToolUse on Edit/Write/MultiEdit/NotebookEdit/Read/Grep/Glob): `engineer` may not edit
  `testGlobs` paths, the gate bank, `.persona` or `.frozen`, and is refused **all** edits when the config is
  unreadable (fail closed); `qa` may not Read/Grep/Glob under `paths.code`. *post* (PostToolUse on
  Bash/Edit/Write/MultiEdit/NotebookEdit) and *stop*: `engineer` gets a working-tree sweep (status + diff vs
  `.frozen`) naming any test/gate path that drifted and the revert command — catches heredocs, `sed -i`,
  `mv`, `git checkout`. `ci/hook_test.sh` grows from 10 to 36 cases in a real git repo.
- **CI negative controls.** `ci/smoke.sh` / `ci/smoke.ps1`: tag-in-notes ignored, skip-marker WARN,
  test_edit_ban FAIL on uncommitted edit / untracked test / rename-out / config tamper / non-ancestor base,
  freeze then PASS via `.frozen` then FAIL on a committed edit, `run_all` exit 2 on unset `suiteCmd`; every
  case twinned on pwsh. A spine prose self-check runs warn-only (the spine fails its own form gate; tracked).
  `ci/target-ci.template.yml`: a PR workflow for target repos so the verdicts are consumed.
- **`intake.md` (new, demand-loaded).** Raw request → Ready item: input classes (rich / sparse / mixed / too
  thin), preservation rule, verbatim request kept, one-goal test with `split-from:` / `kept-whole:`, the
  numbered-question loop (re-ask only the missing), five unknown-finding prompts, the domain-implication
  screen over the non-functional categories, CAP-n before AC-n, and the PO's readiness verdict.
- **`changelog-conventions.md`.** Body gains Verbatim request, Why (force + who + why-now), Success signal,
  Boundaries (Always / Ask-first / Never), Open questions / Assumptions; Bug intake shape; `CAP-n` pre-Ready;
  §6 becomes the **item lines** with a fixed reason enum: `[NEEDS-PO:<reason>]`, `[BLOCKED:<reason>]`,
  `[DEFER] … — evidence:`, `frozen:`, `validated: <base>..<head> accept|decline`, `lesson:`.
- **`definition-of-done.md`.** DoR adds verbatim request, measurable success signal, open questions empty +
  assumptions ratified, boundaries, the non-functional screen, and the **readiness verdict** (PASS /
  CONCERNS / FAIL — "could a worker implement this without inventing a decision nothing records?"). DoD adds
  the `frozen:` SHA + working-tree ban, the four-lens `validated:` line, and deferred-not-fixed.
- **`stages/7_ship.md` rewritten.** Validation brief (HANDED / NOT HANDED / output schema); four lenses —
  conformance, **hunt** (second fresh context, ≥10 findings, "what is missing", no persona framing),
  verification gap ("if this broke, which test fails — read it"), intent alignment against the verbatim
  request; the Orchestrator judges findings independently, assigns severity by consequence, scores (any
  high ⇒ decline; `3×medium + low ≥ 5` ⇒ one more fresh pass); **class routing table** — `spec` writes
  `KEEP:`/`AVOID:` and **resets to the frozen SHA** before Stage 3/5/6 re-derive, `test` → 5, `code` → 6,
  `migration` → 2, `intentional-legacy` → 3, `out-of-range` → `[DEFER]`; `validation-pass:` cap of three then
  `[BLOCKED:non-convergence]`; one `lesson:` per decline; merge policy table.
- **`box-roles.md`.** Item state machine drawn with `Rework:<class>`; terminal states a worker may leave
  (`Ready-for-review`, `PO-attention`, `Died:<gate>`); claim **lease** (default 2× cadence, renewed per loop,
  expired claims reclaimable); gate-fix loop capped at three; PO loop reads open `lesson:` and `[DEFER]` lines
  at intake; Ask-first boundaries are pre-declared `[NEEDS-PO:fork]` triggers.
- **`metrics.md` (new).** Five outcome metrics (first-pass acceptance, surface-backs by reason, test
  challenges by resolution, post-ship defects in 30 days, route share + re-triage), each from an artifact the
  method already writes; how to read them; what they do not claim.
- **Stages 0, 1, 5, 6.** Stage 0: "is it an item yet?" → `intake.md`; **Q0 one goal** before Q1/Q2. Stage 1:
  the unknown-finding pass; CAP → constants. Stage 5: QA read-guard note; **freeze** as a closing step with
  the `frozen:` line. Stage 6: the three-pass hook, test infrastructure in the ban, gate reads `.frozen`.
  Every stage tail now says "read the next stage file fully and follow it" instead of "drop this body from
  context" (an instruction no LLM can execute); inline gate commands no longer point at `gates/README.md`.
- **Context fixes.** `CLAUDE.md` `@`-imports `sdd/constitution.md` — the constitution was pointed at, not
  injected. `AGENTS.md` says what to do when the `$SDD_…` placeholders are still literal. `PROCESS.md`: the
  whole file is §0 (the old "read §0 then stop" sent the reader past §0 for the stage index); the
  maintainer-only section is two lines; demand-loaded list gains `intake.md` and `metrics.md`; the undefined
  "adversarial verify" persona is now the Stage-7 hunt pass; defects route per §3. **Backlog layout
  contradiction resolved:** Mode B is one file per item under `backlog/` at the repo root (`#CL-1`, what
  `fold_check` resolves); `session-lifecycle.md`, `commands/wrap.md` (+ the wrap skill), `commands/README.md`,
  INIT and `#CL-11` no longer describe a single `backlog.md` in the memory dir. `commands/README.md` no longer
  calls v1.7 content "proposed". `gates/README.md` documents the frozen-SHA trust boundary, the root cwd, the
  mandatory suite, the new keys, and the negative-control rule for gate authors.
- **Deferred (SDD-PROP-11 phase 2), listed so no one mistakes them for done:** a JUnit/TRX-based
  `coverage_ran` gate; a machine-readable item-status script and event hooks for an unattended
  orchestrator; `ci/evidence.*` to compute `metrics.md`; the spine meeting its own `prose_check` bar; a
  rendered single-file mechanical lane and persona briefs; a Bash read-guard for the `qa` persona; recording
  the route on a committed artifact so `--mechanical` is not the agent's say-so; PROP-06 `any_match`.

## v1.13.0 — Structure diagram, build plan + read ledger, token readout (per SDD-amend-v1.13.0, 2026-09-03)

Origin: a PO request filed as SDD-PROP-12 — a member-level class diagram approved with the spec and guarded
against deviation; a build plan after approval that sequences files and tells later slices what to read;
token spend and savings measured and reported per slice and per plan. No invariant changes; ten remain.
Every new doc is demand-loaded; `PROCESS.md` §0 grew by one Stage-Index row, one route hop and one
DoD-summary clause.

- **Structure shard** (`*.structure.body.md`, `structureGlobs`). Stage 1 step 6 — the last sub-step of the
  design pass — draws the member-level mermaid `classDiagram` (text is the source; the drawing derives) in
  delta form, `## Added` / `## Changed` / `## Removed`, after the forks are decided, conforming to the area's
  canonical structure shard. Stage 3 approves it **with the spec** (mechanical route: written there, or
  `structure: N/A — <reason>` on the item); the Stage-5 freeze covers it; Stage 6 may not edit it — a
  needed deviation is `[NEEDS-PO:structure]`, **PM-only** (the PO never arbitrates structure; approved ⇒
  the PO replaces the shard wholesale, own commit, and re-freezes); Stage-7 lens 2a reads the diff against
  it, and the fold merges the delta into the area's canonical structure shard, pinned per class with a
  `%%` comment. Private members are the Engineer's; the diagram is the public surface.
- **`structure_check` (sh + ps1, generic).** `--plan`: every structure shard is member-level (a memberless
  class WARNs). `--frozen [sha]`: no structure path differs from the frozen SHA — working tree incl.
  untracked, renames not collapsed, fail-closed on a bad base. Default: the forward trace — every class /
  member under Added / Changed / an unlabelled block resolves to an identifier under `paths.code`
  (`git grep -w`, tracked + untracked, structure shards excluded); a Removed class must be absent (FAIL), a
  removed member still present WARNs. Matching is by name, stack-agnostic. Wired into `run_all` after
  `test_edit_ban`: `--frozen` on the persona route's `--pre-fold` pass only (the fold rewrites the
  canonical shard), the trace on every pass. The reverse trace stays with Validation.
- **Plugin hook.** The `engineer` persona is denied edits to `structureGlobs` paths; the post/stop sweeps
  name structure drift vs the frozen SHA. `ci/hook_test.sh` 36 → 41 cases.
- **Stage 4b — Build plan** (`stages/4b_buildplan.md`; every route, after the test plan). One
  `<ITEM-ID>.buildplan.md` beside the transient spec (`SPEC-9`; archived, never folded): a **file map**
  (structure-shard classes → paths → owner slice), a **sequence** of slices (one persona context × one
  ordered write set; dependencies first, then locality — resume a live agent over re-dispatching, unless
  the persona must be blind or fresh), per-slice **briefs** (stage file + shard-manifest slice +
  audience-filtered ledger rows + filtered gate commands + budget) and the **read ledger**: `read` rows
  (what a slice admitted) and advice rows `range` / `grep` / `pin` / `skip` for later slices, each with
  the file's blob hash and an audience — `qa` rows never point into `paths.code`, Validation gets none.
  Optimizations stated as rules: read once then range; pins over reads; skip lists for the negative space;
  grep anchors where line numbers will drift; per-slice shard manifest; QA's test-body pins for the
  Engineer; a spine load list per slice; the stale-pin guard; budget then readout.
- **`token_ledger` (sh + ps1, helper).** `add` computes hash / full / est (`ceil(chars × tokensPerChar)`,
  default 0.25) and appends the row, refusing a `qa` row into `paths.code`; `verify` prints `STALE` rows
  and exits 1; `report` prints `tokens: <slice> admitted ~A; saved ~V (P%); ledger H/N honoured` per
  slice and a plan line with the planning cost `P`. Savings rule: the whole-file cost an advice row let a
  slice skip, credited only where the slice did not read the whole file. ASCII output so both twins are
  byte-identical; every number recomputable from the table; an estimate from bytes admitted, never billed.
  Config `buildPlan.glob` / `tokensPerChar`.
- **Readout.** Stage 5 and Stage 6 close each slice with the `tokens:` line on the item; Stage 7 §4 (2b/2c)
  folds the structure delta, writes the plan line and archives the build plan; `/wrap` (spine, command and
  skill) reports the session's slice lines; `metrics.md` gains the cost row beside the five outcomes;
  `changelog-conventions.md` §6 gains the `structure` reason, `structure: N/A` and `tokens:` lines;
  `box-roles.md` makes `structure` PM-only; DoR gains the approved structure shard; DoD gains structure
  conformance, the token readout and the archived build plan.
- **CI.** `ci/smoke.sh` / `ci/smoke.ps1`: structure_check plan / trace / planned member missing / removed
  class present / memberless diagram / edited after freeze; token_ledger add / verify / report / qa-row
  refused / stale row; `run_all --pre-fold`. Every case twinned on pwsh. Docs: `gates/README.md` (bank,
  wiring, config, two "what it proves" paragraphs), `spec-format/README.md` (§3 layout, §8 alignment),
  Project Details `SPEC-8` / `SPEC-9`, INIT §5 keys, `host-adapter.md`, plugin README + `sdd-persona`
  skill, `PROCESS.md` Stage Index `4b` + route `0→3→4→4b→7`, `stages/0–7` cross-references.
- **Deferred** (SDD-PROP-12 Status): a language-aware reverse trace as a gate; host-metered token counts
  (`tokenMeterCmd`) beside the byte estimate; mermaid rendering in the compiled spec (`_layout.html`).

## v1.14.0 — Concurrent personas, nested-repo gate banks (per SDD-amend-v1.14.0, 2026-09-22)

No invariant change; still ten. Persona guard: `agent_type` sets the persona with no marker (concurrent
QA/Engineer, PG.1), a `qa` Bash path-token tripwire (PG.4), an attributed `engineer` sweep scoped to its
own Bash calls (PG.5), and nested-repo reads inside the sweep (PG.6). Installer: `install.sh`/`install.ps1`
warn on a nested git repo the gate bank cannot see into and add `--gates-only <target>` to install a
second bank there; both gitignore `sdd/.persona` + `sdd/.persona-state/`. Closes GitHub issues #2, #3.

## v1.14.1 — qa may read test files inside paths.code (per SDD-amend-v1.14.1, 2026-09-23)

Persona guard: qa may read files matching testGlobs, and directories under a `<dir>/**` testGlob, inside paths.code; `..` segments under paths.code denied (PG.3b); closes #4.

## v1.15.0 — Boot update check, careful merge on update, gates on the framework itself (per SDD-amend-v1.15.0, 2026-10-06)

No invariant change; still ten.
- Update check: `install.sh`/`install.ps1 check [--cached]` reports a newer release (exit 3); `--cached` looks up at most once a day, cached inside `.git` so the tree stays clean. The plugin's new SessionStart hook (`update-check.sh`) runs it; `AGENTS.md` adds the boot step for other hosts. The agent asks the human; it never updates unasked.
- Careful merge: `update` hands off to the new release's installer (`handoff` line), then merges project files made from a template three-way against the old template (root carriers, `project-details.md`, concrete project gates, installed commands: `REFRESHED` / `MERGED`), and `gates.config.json` key by key (`CONFIG`: added / template default updated / no longer in the template, kept). An overlap leaves the file untouched beside `<file>.guide-merge` (`CONFLICT`), no usable base gives `<file>.guide-new` (`REVIEW`); either exits 4. New exit codes 3 and 4.
- Gates: `_rules.ps1` matches line by line like `_rules.sh` (grep -E) - `^`/`$` per line, no match across lines; smoke negative control on both twins. `_common.ps1` `Resolve-FsPath`: .NET file reads resolve against the PowerShell location (closes #1); token_ledger likewise. Gate output ASCII (`§` kept: pin syntax).
- Framework self-checks: `ci/spine.gates.config.json` (committed) drives `prose_check` and `constitution_lint` (both strict; constitution_lint: no bashisms, ASCII gate output, builtins-only persona guard) in CI on both runners; `ci/install_test.sh` tests check, the hook, handoff and merge on both installer twins with byte parity.
- Merge safety (Validation R1): a root carrier or installed command is merged only when its first line is the template's; otherwise `SKIPPED` and left alone (also a GUIDE file whose title line was edited: compare it by hand) (a project's own `CLAUDE.md` is never merged against GUIDE's). Line endings are kept (a CRLF file stays CRLF). Any merge error lands in `REVIEW`, never a half-done update; ps1 reads the config with `-DateKind String` where available. A changed config is rewritten as 2-space JSON (one-line objects expand; exotic number spellings such as `1.0` or `1e30` may differ between the jq and pwsh twins). `check` caches only a real answer and is bounded (curl 5 s; gh only without curl); version suffixes (`-rc1`) do not count as newer. ps1 rule engine: a final newline does not add an empty line.
- Fix: `install.ps1` read a lone flag (`update --force`, `check --cached`) as a string and failed with "unknown argument '-'".
- Spine prose: the 20 spine docs over the SDD-PROP-09 form (paragraph share > 35% or a paragraph > 100 words) restructured into bullets and steps - no rule, heading, code block or table row dropped (fidelity-reviewed); the spine now passes its own prose_check, enforced strict in CI.
- Docs: `enforcement-map.md` (every check in flow order, its kind, and why).

## v1.15.1 — qa search guard, configurable plan glob, leaner spine (per SDD-amend-v1.15.1, 2026-10-07)

No invariant change; still ten.
- Persona guard (closes #5): a qa path with a `..` segment is denied wherever it starts; repeated and inner `./` segments and the Windows `\\?\` / `\\.\` prefixes are normalized away; the project root itself maps to the root. Grep/Glob are judged by what they reach (PG.3c): the search root (none = the project root) joined with the Glob pattern or Grep glob (a pattern with no `/` matches at any depth; a Grep glob is split on blanks and commas, a leading `!` counts as everything, a leading `/` anchors to the root). A search at, under or above a `paths.code` directory is denied unless it is confined to tests (its pattern matches a testGlob, or it sits under a `<dir>/**` testGlob; a braced pattern gets neither). A `paths.code` glob with no literal directory (`**/*.cs`) is compared by its last segment. A heuristic; QA scopes its searches to spec and test paths.
- `coverage_check --plan` (closes #6): the plan glob is `--plan-glob` > `paths.plan` > `paths.spec` with its last segment `*X` made `*plan*X` (HTML shards get `*plan*.body.html`) > `spec/**/*plan*.body.md`. Smoke controls on both twins.
- Spine docs: a word-cutting pass (−6.4%), fidelity-reviewed; no rule, heading or table row dropped.

## v1.16.0 — static analysis, mutation testing, real seam checkers (per SDD-amend-v1.16.0, 2026-10-07)

No invariant change; still ten. The bank now checks the code beyond the suite.
- `static_check` (closes #7): a new generic gate, ps1/sh twins. It runs `checkCmd` (lint + type-check + format check), which is **mandatory** like `suiteCmd`: unset is exit 2, and `"none"` opts out on the record. `staticCheck.findingRegex` + `baseline` give the brownfield ratchet: findings above the baseline FAIL, below it PASS with a note to lower it, a non-zero exit with no matching line FAILs, and so does an exit code outside `staticCheck.findingExitCodes` (default 0, 1): a crash after some findings is not a count. `run_all` runs it before `suite_green`; Stage 6 closes on it; Validation re-runs it.
- Per-edit feedback (Claude Code plugin): `hooks/static-feedback.sh`, PostToolUse on Edit/Write/MultiEdit. It runs `staticCheck.fileCmd` on the edited file under `fileGlobs` (default `paths.code`) and hands the findings back at once (exit 2); the edit stands.
- Rule kind `command` (closes #8): any rule gate (`constitution_lint`, `seam_conformance`, `qa_import_ban`) can run a real checker (import-linter, dependency-cruiser, ArchUnit, NetArchTest, go-arch-lint). Exit 0 passes; a failure prints the last 10 output lines.
- `mutation_check` (closes #9): a new optional gate, ps1/sh twins. `mutation.cmd` runs with `{base}` set to the QA-frozen SHA, so it can mutate only the diff. With `scoreRegex`, the score is compared with `minScore`; without it, the exit code decides; unset prints "not configured". Validation's verification-gap lens reads the surviving mutants: each in changed code is a `test` finding, routed to QA.
- Integrity: the default `testGlobs` now lists linter, mutation and architecture-checker config files, so they freeze with the tests. The docs say to ban inline suppressions with a `constitutionRules` row.
- INIT §5 proposes `checkCmd`, `fileCmd`, `mutation.cmd` and seam checkers per detected stack (table in `gates/README.md`). Project Details gains `TOOL-7` (static check) and `TOOL-8` (mutation).
- **Updating:** the config merge adds `checkCmd` as a placeholder, so `static_check` exits 2 and the bank stops until you set it (or set `"none"`).
- Hardened before release, after an adversarial review:
  - Configured commands run with stdin closed, so a command that reads stdin can no longer swallow the later rules and PASS.
  - Invalid `findingRegex` / `scoreRegex` values, inline flags and lazy quantifiers are config errors (exit 2), never a silent count.
  - `to_ere` rewrites `\d`/`\w`/`\s` inside brackets (`[\d.]` -> `[0-9.]`), so both twins read them alike.
  - `false`, oversized and `.`-only numbers are rejected identically in both twins.
  - Multi-line commands are refused, because `cmd /c` runs only the first line.
  - The hook strips the root correctly on non-ASCII paths.
  - Each fix has a smoke negative control on both twins.
- `flow.html`: an animated flow map (route x host tier x deployment x coverage, plus the gate switches), published on GitHub Pages beside the landing page, which links to it.

## v1.16.1 — ledger cells may hold a pipe (per SDD-amend-v1.16.1, 2026-10-13)

No invariant change; still ten.
- `token_ledger` (closes #11): `add` wrote a grep pattern with a `|` (alternation) unescaped, so the row split into extra columns; `verify` read part of the pattern as the hash and reported a false STALE (exit 1), and `report` misread `full`/`est`. Now every free-text cell (by, for, path, range, note) is written with `|` as `\|` (tabs and newlines become blanks), and rows split on unescaped pipes only. Escaping is lossless (a literal `\|` round-trips), and GitHub's table rendering shows `\|` as a pipe. A `pin` note keeps its `|` instead of being rewritten to `/`. A 1.16.0 row with a raw `|` in `range` still reads: its last four cells are taken from the right.
- `token_ledger.ps1` counted grep matches case-insensitively (`-match`), while the sh twin's `grep -E` is case-sensitive, so the twins wrote different `est` values. ps1 now uses `-cmatch`. The sh twin prints `STALE` and `LEDGER` lines with `printf`, so a pattern backslash is not read as an escape under dash.
- Smoke: a grep alternation, a literal `\|`, a pin note with `|` and a legacy unescaped row all verify current and report identically on both twins.

## v1.16.2 — fold_check reads whole clauses (per SDD-amend-v1.16.2, 2026-10-16)

No invariant change; still ten.
- `fold_check` (closes #10) reported false failures on HTML specs. The fixes:
  - **A clause is its definition span.** It runs from the line that defines it (an `id=`/`name=` or `{#..}` anchor whose value is a clause-id, or a Markdown heading / list / table / bold line that starts with the id) to the next definition or heading. One pin anywhere in the span covers the clause, so a pin at the end of a multi-line `<li id="X.N">` counts. Before, the pin had to sit on the same line or the next one.
  - **Only definitions are checked.** A clause-id cited in another clause's text (`... (DISC.8) ...`) defined nothing and was reported UNPINNED in a shard that never defined it.
  - **Only changed clauses are checked.** The gate checked every clause-id in every changed shard. Now it reads `git diff -U0` against the base and checks only clauses whose span holds a changed line. A pure deletion inside a span counts as a change. With git absent, every clause is checked as before.
  - **The newest pin decides.** When a span holds several pins, the unit with the latest date is resolved.
  - A shard with no definitions at all falls back to the old rule (a pin on the clause-id line or the next one) and prints a NOTE.
  - **Mode B single-file backlogs resolve.** A unit resolves by a `<unit>*` file under `backlogRoot` (as before), or by a heading or anchor naming it inside any file there. `backlogRoot` may also name one backlog file. `UNRESOLVED-UNIT` now says what was searched, and so does a strict `resolveCmd` failure.
- Smoke on both twins: a pin at the end of a multi-line HTML clause, a cross-referenced id, an unchanged unpinned clause, an edited unpinned clause, a single-file backlog, a heading in a backlog directory, and an unknown unit.

## v1.17.0 — the stage board (per SDD-amend-v1.17.0, 2026-10-16)

No invariant change; still ten. Upstreamed from the 4x adopter's board (closes #12), generalized.
- **`board/` (optional, Mode B, node >= 18, built-ins only):**
  - `board.mjs`: the CLI and shared module. `board.json` (path `board.file`) holds sprint membership, stage, team and a one-line note, one item per line in a fixed key order. Every write locks `board.json.lock`, re-reads, writes a temp file and renames it. Items stay in the backlog (`foldCheck.backlogRoot`), so titles and bodies are never copied. `done` closes the backlog item and marks the board item done in one run. `check [--fix]` reports drift; `prune <days>` leaves retention to the project.
  - The backlog is a directory of item files (closed = a `shipped:` line, `#CL-4`) or one file of rows (`##`-`####` headings or `- ` bullets led by the unit-id; closed = a `shipped:` line, or the row is in `board.store.closed`). A line starting `SHIPPED ` also counts, matching the older Stage 7 wording.
  - Stage ids are parsed from `PROCESS.md`'s Stage Index at run time; `board.stageLabels` and `board.columns` shape the board (default grouping: To Do, Triage, Design & Spec, Test plan & QA, Engineer, Validate & Ship, Done). Stage 7 stays one column.
  - `serve.mjs` + `board.html`: a live view that runs as a standing site, with no Claude Code session needed. It has stage columns, teams, swimlanes, drag-and-drop, an issue drawer and a backlog tab, with updates by server-sent events. It binds loopback, refuses foreign Host and Origin headers, and never runs `done`. Hosting: `compose.yml` (one `docker compose up -d`, stock node image, repo bind-mounted) or `iis-setup.ps1` (ASP.NET Core Module, grants only the paths `board.mjs paths` names). A supervised server restarts on a code change; open pages reload when the page changes.
  - `hook.mjs`: a dispatch brief with a `Board: <KEY>` line moves the item to its persona's stage (`board.dispatch`, default qa 5, engineer 6, validation 7). It never blocks.
- **Plugin:** `hooks/board-dispatch.sh` (PreToolUse on Agent/Task; a no-op without node or a board) and the `board` skill. `commands/board.md` for other hosts.
- **`board_check`** (sh/ps1 twins, no node): drift between board and backlog FAILs in `run_all`; unset `board.file` = "not configured". `--ship <KEY>` also requires the item done and closed, at Stage 7's record-ship step.
- **Docs:** `box-roles.md` §Teams (several orchestrator sessions on one box); project-details `#CL-12` (board) and `#CL-13` (teams); the `Board: <KEY>` brief line (`stages/4b_buildplan.md` §3); Stage 7 step 4 now writes `shipped: <sha> <date>` as `#CL-4` does, with `/board done` + `board_check --ship`; INIT's optional board step; gate config `board` section.
- **Tests:** `ci/board_test.sh` (CLI on both layouts, parallel writers, server, SSE, hook) runs in CI; `board_check` controls on both smoke twins.
- Mode A ships no local board: the tracker is the board.

## v1.17.1 — HTML structure diagrams, link_check skipGlobs, persona guard in worktrees (per SDD-amend-v1.17.1, 2026-10-20)

No invariant change; still ten.
- `structure_check` (closes #13) read only Markdown ```` ```mermaid ```` fences, so every HTML structure shard (`*.structure.body.html`) failed `--plan` ("has no member-level classDiagram") and the trace. Both twins now also read a `<pre>` whose open tag names `mermaid` (`<pre class="mermaid">`): the diagram may start on the open-tag line and end on the `</pre>` line, and `&lt;` `&gt;` `&amp;` `&quot;` `&#39;` are decoded, so `&lt;&lt;interface&gt;&gt;` is a stereotype, not a member. `<h1>`–`<h6>` Added / Changed / Removed headings mark the sections. Reported line numbers are those of the file. The workaround (a hidden Markdown copy of each diagram) can go.
- `link_check` (closes #14) read the file part of every relative href as a shard name, so a link to a repo file that is not a shard (`../../docs/research/X.md`) failed with "no such shard". New optional key `linkCheck.skipGlobs`: project-root globs; a relative href whose file part, resolved against the linking shard's directory (a leading `/` is the project root, `.` and `..` folded), matches one is not checked. Default none, so nothing changes until it is set. In the config template and `gates/README.md`.
- Persona guard (closes #16, PG.10): the hook took its root from `CLAUDE_PROJECT_DIR`, which a sub-agent working in its own git worktree shares with the session. The sweep then diffed the session's primary checkout: another lane's change there was flagged as the engineer's, and a test edit made in the worktree was not seen at all. The root is now the nearest ancestor of the hook input's `cwd` holding both `.git` and a gate config, so a worktree is guarded and swept against its own markers, `gates/.frozen` and tree; `CLAUDE_PROJECT_DIR` is the fallback. A nested test repo (PG.6) has no gate config, so the walk passes over it. Builtins only (PG.9).
- Tests: smoke on both twins (an HTML `<pre>` diagram passing `--plan` and the trace, a missing member named on its own line, a removed class still present; a link to a non-shard file failing, then skipped by `skipGlobs` while another still fails); `ci/hook_test.sh` PG.10 (a real `git worktree`: primary dirt ignored, worktree dirt swept, a subdirectory cwd, a Windows drive-letter cwd, and the fallbacks).

## v1.18.0 — review gates: retire_check, red_check, affected_tests, findings ledger (per SDD-amend-v1.18.0, 2026-10-29)

No invariant change; still ten. Checks that needed an LLM reviewer become mechanical, so Validation's budget goes to conformance and intent.
- `retire_check` (closes #18): retired names are the union of `gates/.retired` (`old -> new` lines; `retireCheck.file`) and auto-derived tokens (`retireCheck.identRegex`: in a removed line of the `paths.code` diff vs the base, in `paths.code` at the base, whole-word absent now). A hit is a whole-word occurrence in `paths.spec`, `testGlobs` or `retireCheck.extraGlobs`, minus `excludeGlobs`, `allow` names and lines matching `tombstoneRegex` (the `lifecycle-states.md` markers). `mode` warn (default) / strict / off; no section = "not configured". `git diff` and `git grep -w`, no per-file loops. In `run_all` after `static_check`.
- `red_check` (closes #19): the tests added or modified between the branch point and the frozen SHA run via `redCheck.cmd` with `{tests}` (file stems joined by `redCheck.joiner`) on the frozen tree. A line matching `redCheck.passRegex` (group 1 = name) is a passed test; any not matched by `redCheck.allowGreen` FAILs and routes to QA. Refuses a tree whose `paths.code` differs from the frozen SHA. Not in `run_all`: Stage 5 exit, after `freeze`.
- `affected_tests` (closes #20): keys = file stems of the changed `paths.code` files + `affectedTests.extraStems`; affected = changed test files + test files with a whole-word key hit. `--list` prints them; otherwise `affectedTests.cmd` runs with `{tests}` and the gate fails when it does. Not in `run_all`: Stage 6 exit and the two-tier ship gate.
- `findings_check` (closes #21): `findings.glob` (default `**/*.findings.md`); a line `F<n> [HIGH|MED|LOW|INFO] ...` must end `| fixed <7-40 hex>` or `| defer <evidence>`. Anything else FAILs, "accepted" included. In `run_all` before `fold_check`.
- Stages: 5 runs `red_check` after the freeze (a green test returns to QA); 6 exits on `retire_check`, `affected_tests`, `static_check`; 7 has Validation write `<unit>.findings.md`, the Orchestrator set severity and dispositions, and a fix round followed by a delta re-review (fresh context, `validated-head..new-head` plus the findings file; confirms fixes, hunts only in the delta, defers a new non-HIGH finding outside it). `definition-of-done.md` and `enforcement-map.md` follow.
- Config: `retireCheck`, `redCheck`, `affectedTests`, `findings` in the template and `ci/spine.gates.config.json`. `redCheck.globs` / `affectedTests.globs` (default `testGlobs`) exist because `testGlobs` also lists runner config, whose stems are not tests.
- Tests: smoke on both twins (a PASS and a FAIL per gate, plus the config errors; fake `cmd`s, no test runner).

## v1.19.0 — fold without provenance pins; declared, live clauses (per SDD-amend-v1.19.0, 2026-11-06)

**Invariant 7 amended** (closes #17); still ten. Was: "fold the unit into the canonical spec, pinned `(§X per <unit-id>, date)` — maintained, not queried later". Now: fold at the clause it changes, as terse current-state text with no provenance, rulings or history in the spec. The spec change is committed by itself, and its message names the unit and says why. Drift class: pins, dates and rulings piled up on clauses until the spec stopped reading as current state, and every stage paid the context for history it never used (one adopter section needed a wholesale rewrite to strip them). The changelog item and git already hold that provenance.
- `fold_check` (both twins) judges commits instead of pins. Every non-merge commit in `<base>..HEAD` that changes a live spec shard must change only spec-home files: `paths.spec`, `paths.archive`, `structureGlobs`, `buildPlan.glob`, `foldCheck.backlogRoot`, and `foldCheck.allowGlobs` (new, default `spec/index.html`). Otherwise it is MIXED. Its message must name a `unitIdRegex` unit, and one named unit must resolve (NO-UNIT / UNRESOLVED; same resolvers and `--strict`). A line it adds to a shard must not carry `per <unit-id>, YYYY-MM-DD` (PROVENANCE). A live spec shard modified or untracked in the tree FAILs as UNCOMMITTED. No git is now exit 2 (was: all shards + NOTE). A pin already in the spec is not flagged until its clause changes.
- Docs: `stages/3_spec.md` (no in-text provenance; the commit message names the unit), `stages/7_ship.md` §4 (step 2 commits the fold by itself; no `%%` pin in structure shards), `definition-of-done.md`, `changelog-conventions.md`, `spec-format/README.md` §4 / §7, `project-details.template.md` `#CL-5`, `metrics.md` (post-ship defects join on the fold commit), `PROCESS.md`, `enforcement-map.md`, `INIT.md`, `gates/README.md`, `flow.html`, `welcome.html`, and README "Provenance".
- The `install.sh update` overwrite reported on #17 (a local constitution amendment and its changelog entry reverted silently) is not changed here. The spine files are replaced on update by design. Upstreaming the wording removes this adopter's need for the local amendment.

Clause gates (closes #23, #24):
- `_common.sh` / `_common.ps1`: `clause_decls` / `Get-ClauseDecls` is the one reading of a declaration. An ID is declared by its own anchor (`id=`, `name=`, `{#..}`, `<!-- §..`), or else as the first ID of an anchored, heading, or list / numbered / bold definition line. Every other occurrence is a citation. A declaration whose line matches `clauseRetiredRegex` (new; default `\[(SUPERSEDED|MOVED|REMOVED) <date>`) is retired. `archive_alt` / `drop_archived` (`Get-ArchiveRegexes` / `Remove-Archived`) read `paths.archive` (new; default `spec/archive/**`).
- `link_check` (#23) declared every clause-ID on an anchored, heading or definition line, so the IDs a clause body cites were never checked. Only the declaration counts now, and citations must resolve. A live line citing a retired clause is WARNed. Archive shards are not read, and an href into the archive is not checked.
- `coverage_check` (#24) collected every clause-ID token in `paths.spec`, archive included, so a tombstoned clause, or a clause retired after its working spec was archived, was "uncovered" forever. The clause set is now the declared, live clauses outside the archive; a tag on a retired clause FAILs as RETIRED-CLAUSE (dangling). No declaration anywhere falls back to every ID, with a NOTE. A table row declares nothing (as in `link_check` before): anchor a table clause.
- `structure_check`, `prose_check` and `fold_check` skip `paths.archive`; `retire_check` excludes it.
- Gates call `cmd.exe` by name, not via `$env:ComSpec` (closes #22, a Bitdefender heuristic quarantined `_common.ps1`).
- Tests: smoke on both twins. #23: a clause citing an undeclared ID. #24: a tombstone plus an archived copy PASS, a retired citation WARNs, a retired tag FAILs. #17: a lone spec commit PASSes with both backlog layouts; MIXED, NO-UNIT, UNRESOLVED, PROVENANCE and UNCOMMITTED each FAIL.

## v1.20.0 — qa_import_ban required; the verdict names gates not run (per SDD-amend-v1.20.0, 2026-11-24)

No invariant changed; still ten. Drift class: a gate the standard relies on was skipped silently. `AGENTS.md`, `host-adapter.md` and `INIT.md` say `test_edit_ban` + `qa_import_ban` enforce the QA/Engineer split structurally at Tier B, and Stage 5 exits on "`qa_import_ban` passes", but `run_all` printed `(skipped: cp ...)` and then `ALL GATES PASSED` when the template was never copied. One adopter shipped every unit for five days with the gate never run.
- `run_all` (both twins, closes #25): `qa_import_ban` is required on the persona route. No concrete script ⇒ `FAIL qa_import_ban: no concrete gate` and exit 2, at the gate's place in the order. `"qaImportRules": "none"` is the opt-out on the record: the bank prints `PASS qa_import_ban: opted out` every pass, whether or not the script was copied. `--mechanical` / `-Mechanical` skips a missing gate (no QA persona); a copied gate runs on every route, as before.
- `run_all` prints `>>> NOT RUN: <gate (reason), ...>` above `>>> ALL GATES PASSED`, naming each gate the pass did not run: `constitution_lint` / `seam_conformance` with no concrete script, `qa_import_ban` opted out or skipped on the mechanical route, `test_edit_ban` on the mechanical route, `fold_check` pre-fold. The verdict line and the exit codes are unchanged. `constitution_lint` and `seam_conformance` stay optional. A gate that reports its own "not configured" (`mutation_check`, `board_check`, `retire_check`) or opt-out (`static_check`) still says so on its own PASS line and is not repeated there.
- `qa_import_ban.template.*`: `"none"` PASSes as opted out when the gate is run directly; the empty-array message names the opt-out.
- `/sdd-gates` filter admits `>>> ` lines, so the verdict, a `GATE FAILED` and the `NOT RUN` line reach the reader (they were filtered out).
- Docs: `gates/README.md`, `enforcement-map.md`, `INIT.md` §5, `stages/5_qa.md`, `stages/7_ship.md`, the config template comment, `flow.html`.
- On update: a persona-route project with no `qa_import_ban.*` goes red (exit 2) at that gate until it copies the template and authors a rule, or sets `"none"`.
- Tests: smoke on both twins. A missing gate on the persona route exits 2 and prints no `ALL GATES PASSED`; the mechanical route skips and lists it; a copied gate with a rule runs; `"none"` PASSes in the gate and in the bank; the `NOT RUN` line is checked on the clean and pre-fold passes.

## v1.21.0 — amend_check: an amended clause needs a changed test (per SDD-amend-v1.21.0, 2026-11-24)

No invariant changed; still ten. Drift class: invariant 6's trace is per clause-ID, and the one update method replaces a clause's text under the same ID. A unit that amended an already-tested clause therefore passed `coverage_check --plan` and `coverage_check` on the tag of the test that proved the old text. One adopter unit listed 18 amendments in a table under its working shard; 6 reached Stage 7 lacking a test or code, one with neither (closes #26).
- Not adopted: a second ID per amendment (`AMD.n`, the reporter's workaround). After the fold the working shard is in `paths.archive`, which the clause gates no longer read (v1.19.0), so a tag on `AMD.n` would be UNKNOWN-CLAUSE in the post-fold pass: the tests need re-tagging after the freeze, or the amendment IDs stay in the canonical spec.
- `amend_check` (new, both twins). Amended = a clause declared live at the branch point and now whose block text differs. A block is the declaring line (`clause_decls` / `Get-ClauseDecls`) up to the next declaration or heading, whitespace collapsed, over the live shards outside `paths.archive`; consecutive declaring lines of one ID (a wrapped clause with a trailing anchor) are one block. The comparison is the set of block texts per ID, so a redeclaration in a working shard and the folded canonical text both read as amended, and a moved or reflowed clause does not. A new clause and a retired clause are not amended (`coverage_check` owns both).
- Proven = a file carrying `<testClauseTag><id>` was added or changed between the branch point and the working tree (untracked included): a test file under `testGlobs` minus `testTagExcludeGlobs`, or with `--plan` / `-Plan` a plan shard (`--plan-glob` > `paths.plan` > the `coverage_check` default). Excused = a line `Wording-only: <ids>` in a commit message in `<branch point>..HEAD`. The rest print as `  AMENDED <id>  (declared in ...)`.
- `amendCheck.mode`: `warn` (default, also when the section is absent; exit 0) / `strict` (exit 1) / `off`. Branch point: `--from <sha>`, else `merge-base(baseRef, HEAD)`, else `origin/<baseRef>`. On the base branch only uncommitted work is judged, and the PASS line says so. No branch point: `warn` skips, `strict` is exit 2.
- Limits: file granularity (any change to a file carrying the tag counts; `red_check` is the proof the changed test is red first). A table row or a "becomes X" note declares nothing and is not seen: the working form is a redeclaration.
- `run_all`: `amend_check` runs after `coverage_check` in every pass.
- Docs: `stages/3_spec.md` (the working form of an amendment; `Wording-only:`), `stages/4_testplan.md` (`amend_check --plan`), `stages/5_qa.md`, `stages/7_ship.md`, `gates/README.md`, `enforcement-map.md`, the config template (`amendCheck`), `flow.html`. `/sdd-gates` admits `  AMENDED` lines.
- Tests: smoke on both twins, in a scratch repo: nothing changed on the base branch; a clause redeclared in the working shard with its test untouched FAILs and names it, a reflowed clause and a new clause are not named; `--plan` FAILs then PASSes with a plan shard; a changed tagged test PASSes; `warn` exits 0; `Wording-only:` excuses; the clause is still amended after the fold; `strict` with no branch point is exit 2.
