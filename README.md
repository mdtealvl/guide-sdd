# GUIDE SDD — Gated, Unified, Intent-Driven Engineering

> **v1.21.0 — 2026-11-24.** A reusable, token-efficient, spec-first / persona-split development
> method that drops into large, multi-developer projects worked by humans **and** AI agents. It
> merges two mature in-house practices (Mistwright's *How We Work*, Polars' *How To Develop*) with
> the published SOTA into one copyable **spine** + a small, indexed **per-project surface**.

**Start here:** the rendered welcome page (the 5-minute tour) is at **<https://mdtealvl.github.io/guide-sdd/>**;
the agent's front door is `START_HERE.md`; adopting it is **Install** below.

## Name

**GUIDE SDD** — *Gated, Unified, Intent-Driven Engineering*, a spec-driven development (SDD) method.
Display name `GUIDE`; repo and plugin slug `guide-sdd`; internal short name `sdd` (spine directory
`sdd/`, `SDD_*` env vars, `SDD-PROP` / `SDD-amend` unit IDs) — unchanged, so adopting repos never rename
paths. Renamed 2026-09-02 (was "SDD"); history keeps the old name.

**License:** MIT, © 2026 Voyager Labs (`LICENSE`). The GUIDE SDD name identifies this framework; please
call a fork something else.

## Install

Three routes, one repo (`github.com/mdtealvl/guide-sdd`):

1. **Zip** — download `guide-sdd-X.Y.Z.zip` from the Releases page, unzip, open `sdd/START_HERE.md`.
2. **Installer** — from your repo root, with the scripts taken from the zip or the repo:
   - Windows: `pwsh install.ps1 install --carriers claude,copilot --commands`
   - Linux/macOS: `sh install.sh install --carriers claude,codex --commands`

   Vendors the spine to `sdd/`, places the carriers you name, installs the session commands, seeds
   `gates.config.json`, writes `sdd/.sdd-manifest.json`, and stops at INIT §1a — the box tier/role and the
   three ASKs stay yours. Later: `check` (is a newer release out? exit 3 if so; `--cached` looks up at
   most once a day — agents run it at boot, the plugin at session start), `update` (refuses on a dirty
   tree or locally edited spine files; never deletes; then **merges** your project files made from a
   template — root carriers, `project-details.md`, copied project gates, installed commands — three-way
   against the old template, and `gates.config.json` key by key with your values winning; a conflict
   leaves your file untouched beside a `.guide-merge`, exit 4) and `doctor` (every file whose hash
   differs from the manifest; exit 1 on any).
   `--version vX.Y.Z|latest`, `--dest`, `--source <dir|zip>` (offline), `--force`. A pre-manifest copy of
   the spine is adopted with `install --force`.
3. **Claude Code plugin** — `/plugin marketplace add mdtealvl/guide-sdd`, then `/plugin install
   guide-sdd@guide-sdd`. Adds `/sdd-init` (runs the bundled installer, then INIT from §1a), `/sdd-update`,
   `/sdd-doctor`, `/sdd-gates`, `/sdd-persona`, and `/wrap` `/stash` `/unstash` without copying, plus a
   persona guard hook: an `engineer` persona cannot edit tests, the structure diagram or the gate bank
   (and the working tree is swept for drift after each write), and a `qa` persona cannot read
   `paths.code`; and a static-feedback hook that lints each file as the agent writes it
   (`staticCheck.fileCmd`). See `plugin/README.md`.

## The core idea (in four lines)

1. **Spec is the source of truth.** Code conforms; when they disagree the code is the bug.
2. **Intent drift is the adversary.** Every rule is an anti-drift mechanism.
3. **One mind writing spec+tests+code transcribes its misread into all three** — so for risky
   work, split the jobs across independently-scoped agents (the **persona loop**).
4. **Match ceremony to risk.** A 2×2 routes each unit to the cheapest sufficient process.

The full non-negotiables are the **ten invariants** in `constitution.md` (tiny, always loaded).

## The artifact stack

| Layer | File(s) | Loaded |
|-------|---------|--------|
| Entry point | `START_HERE.md` | first read / bootstrap |
| Agent carrier — per-host always-load stub | `AGENTS.md` (canonical) · `CLAUDE.md` (routes to it) · `.github/copilot-instructions.md` (shim) | **Always** (the host's rules file) |
| Spine: host adapter — load-verbs → each agent tool | `host-adapter.md` | On demand |
| Constitution — the 10 invariants | `constitution.md` | **Always** (via the agent carrier — `host-adapter.md`) |
| Constitution amendment log | `constitution.changelog.md` | On demand (audit) |
| Process spine — stage router/index | `PROCESS.md` | **§0 always**; stage bodies on demand |
| Stage playbooks | `stages/0_triage.md` … `stages/4b_buildplan.md` … `stages/7_ship.md` | One at a time |
| Spine: box roles + surface-back | `box-roles.md` | On demand |
| Spine: changelog/ticket conventions | `changelog-conventions.md` | On demand |
| Spine: DoR + DoD lifecycle gates | `definition-of-done.md` | On demand |
| Spine: greenfield vs brownfield | `greenfield-vs-brownfield.md` | On demand |
| Spine: discover spec (brownfield characterization) | `discover-spec.md` | On demand |
| Spine: lifecycle states (retiring things) | `lifecycle-states.md` | On demand |
| Spine: session/context lifecycle (wrap, stash/unstash) | `session-lifecycle.md` | On demand |
| Session-lifecycle commands (Tier-A impl) | `commands/` (`wrap` · `stash` · `unstash` + README) | Installed to host command dir |
| Gate bank | `gates/` (generic + project gates as `.ps1`+`.sh` pairs, runner, config template) | Run, not loaded |
| Enforcement map — every check in flow order, gate vs hook vs script vs human, and why | `enforcement-map.md` | On demand (reference; no stage loads it) |
| Spec format standard | `spec-format/` (`README.md` + `build.ps1` / `build.sh`) | On demand |
| Project details (7 indexed sections) | `project-config/project-details.md` | The cited section only |
| Init / onboarding | `project-config/INIT.md` | Once, at adoption |

**The spine** (`constitution.md`, `PROCESS.md`, `stages/`, `host-adapter.md`, generic `gates/`,
`spec-format/`) is copied verbatim into every project and never edited per project — it names no stack,
seam, tracker, **or agent tool** (the spine speaks in load-verbs; `host-adapter.md` is the one place
tools are named). **The project-specific surface** is `project-config/project-details.md` +
`gates/gates.config.json` (paths, `clauseIdRegex`, and the inline `constitutionRules[]` /
`seamRules[]`). **The per-host surface** is the carrier file (`AGENTS.md` / `CLAUDE.md` /
`.github/copilot-instructions.md`) + the `$SDD_HOST_TIER` stamp — all small, indexed, addressable.

## The 2×2 right-sizing summary

Decided once in Stage 0 (Triage) and recorded; everything downstream reads that decision.

| | **Misread cheap / obvious** | **Misread expensive / non-obvious** |
|---|---|---|
| **Not decomposable** | **Mechanical** — single-context: stages 0 → 3 → 4 → 4b → 7 | **Coupled + risky** — full persona loop: stages 0–7 |
| **Decomposable into slices** | **Independent + simple** — parallel dispatch of worktree workers; mechanical lane per worker | **Independent + risky** — parallel dispatch; persona loop per worker |

Routes **compose** (e.g. contract-first FE/BE split, then a persona loop per lane). Conservative
default: **touches >1 project-details seam → at least the persona bar.** Project-specific escalations
(e.g. "money path → always persona") live in Project Details §7. Never silently up/downgrade — re-triage
explicitly and record it.

## How staged loading keeps it cheap (the headline feature)

The framework never loads itself wholesale. The always-loaded surface is **≈1.6k tokens**:
`constitution.md` (tiny) + `PROCESS.md` §0 — the **boot protocol**: router, a load manifest (with the
Project Details *seam index*, so seams are discoverable), a precedence stack, a discrepancy/halt
protocol, and a DoD summary — carried by a ~9-line stub (`AGENTS.md`; `CLAUDE.md` routes to it, Copilot
via a shim — `host-adapter.md`). §0 is deliberately fatter than
the constitution: that's the bounded cost of making seams discoverable and "Done" knowable in every
context. Everything that scales with project size — the 8 stage bodies, gate
scripts, spec shards, the 7-section project details, the changelog — is **demand-loaded** at shard
granularity.

`PROCESS.md` §0's first instruction is literally: *read this, then stop; load only your current
stage; return here for the next.* Sub-agents (QA / Engineer / Validation) are spawned with a
**hand-assembled scoped context** — constitution + their single stage file + named spec shards +
named project-details seams — and never the router, sibling notes, or transcript. That physical exclusion
is what enforces the two independences. Standing cost is therefore ~constant regardless of project
size. Mapped onto each host's mechanics (`host-adapter.md`): the agent carrier (always), stage files as
on-demand reads / slash-commands, and personas as scoped sub-agent contexts (Tier A) or fresh sessions
(Tier B).

**The read ledger (v1.13) measures the other half.** Demand-loading governs what *framework* text a
context admits; the Stage-4b build plan governs what *codebase* text it admits. It sequences the unit into
slices and writes a ledger of what each later context must read — line ranges, grep anchors, pasted
signatures, files not to open — hash-guarded against staleness and filtered by audience so QA stays blind.
`token_ledger` then reports admitted vs saved tokens per slice and per plan, so the token economy is
measured on the item, not asserted.

## Adopt it on a new project (7 steps)

Walk `project-config/INIT.md`. In short:

1. Copy the spine into the repo (`sdd/`).
2. Wire the agent carrier — `AGENTS.md` holds the ~9-line stub (constitution + `PROCESS.md` §0);
   `CLAUDE.md` routes to it, Copilot via `.github/copilot-instructions.md` (`host-adapter.md`). The
   stub also surfaces this box's role (`$SDD_BOX_ROLE`, default `po`) — see `box-roles.md`.
3. **Choose changelog mode** — prompted at init: external tracker (Jira/Linear/…) vs lighter
   on-disk backlog. The fold-on-ship invariant is identical in both modes.
4. **Choose spec format** — prompted at init: Markdown→HTML (default) vs raw HTML. Either way,
   each subsection is a **content-only** shard compiled into one navigable index.
5. Instantiate `project-details.md` from the template; register your architecture seams (§1).
6. Fill `gates.config.json` (paths + `clauseIdRegex` + suite command); add your project-specific
   gate rules as inline `constitutionRules[]` / `seamRules[]` entries in that same config.
7. Run the gate smoke test; confirm the generic gates pass/fail correctly. Green = adopted.

## Evolving the standard — opportunistic rewrites (C3c)

**This framework improves the same way a spec does: Patch / Amend, opportunistically,
never big-bang.** The SDD package is a dogfooded spec governed by its own constitution. When
running a project teaches you something about the *process*, the project that hit the gap fixes
the process file **in the same exchange** — never a conversational artifact, never a scheduled
"rewrite the method" project (mirrors "doc updates land in-flight per slice").

- **Patch** — in-place edit to a stage/gate/spec-format file (typo, clarification, tightened wording).
- **Amend** — a versioned entry (`## vN Amendment — <topic>` here + `constitution.changelog.md`) for a
  substantive new step or gate.
- Either way the doc text is **replaced wholesale** — no struck-through, bracketed, or dated strata; a wrong
  rule is corrected in place and the correction recorded in the changelog + git (v1.9). Product specs use
  the one update method in `stages/3_spec.md`.

Discipline:
- **Scope.** The constitution's invariants change **only by Amend** and **only** the ten
  invariants; operational detail flows down to a stage file or the project details. If a proposed change
  would grow the always-loaded core, it belongs elsewhere.
- **Provenance.** As for a product spec clause, none in the text: the change lands in a commit of its
  own naming the amendment and why, and is logged in `constitution.changelog.md`, so the process's own
  evolution is back-derivable from git and the changelog.
- **Promulgation.** New projects adopt the *current* spine; this is the standard going forward.
  Improvements propagate by **re-pulling the package**. A project's local `project-details.md` /
  `gates.config.json` is **never overwritten** by a standard update — the spine/project-details split
  guarantees it. A project that needs different behaviour expresses it in its project-details/config,
  never by forking the spine.

### v1.1 Amendment — box roles, changelog conventions, DoR/DoD (2026-06-24)

Three interlocking, stack-agnostic spine docs (demand-loaded), plus cross-reference edits to
the constitution, `PROCESS.md` §0, INIT, Project Details §4, and stages 0/3/7:

- **`box-roles.md`** — the deployment-role layer (orthogonal to per-feature personas). A **PO
  box** has full authority (triage, design, spec authoring, fork decisions, merge); a **worker
  box** has execution authority only and runs the **surface-back protocol** — on any ambiguity,
  spec-bug, or above-convention decision it writes the concern to the changelog item and stops,
  never guessing or patching the spec. This is the distributed form of "ambiguity = spec bug,
  orchestrator-mediated, never resolved in conversation." Role is set per-box, uncommitted
  (`SDD_BOX_ROLE`, default `po`).
- **`changelog-conventions.md`** — the well-formed-entry standard (Story/Bug/Task/Spike;
  imperative scoped title; ACs as EARS clauses `<ITEM-ID>/AC-n` that fold into the spec on
  Done; surfacing templates). Identical content standard in changelog Mode A and Mode B;
  Project Details §4 binds only the storage/state mechanics.
- **`definition-of-done.md`** — the two lifecycle gates as literal checklists: **DoR** (the
  Stage-0 / worker-pickup entry bar) and **DoD** (the Stage-7 consolidated exit bar the
  Validation checklist enforces).

### v1.2 Amendment — brownfield, lifecycle states, PowerShell+Bash gates (2026-06-24)

- **`greenfield-vs-brownfield.md`** — a per-unit stance. Greenfield (new) authors the spec fresh;
  brownfield (existing code, no spec) reconstructs only the slice it touches and **flags** any gap
  rather than inferring intent from code. The escalation chain: discovering agent → PO (arbitrate if
  obvious) → PM. Wired into constitution invariant 1, Stage 0 triage, Stages 1 & 3.
- **`lifecycle-states.md`** — retire anything (clause, doc, config, code) with an explicit lifecycle
  state (deprecated/superseded/moved/removed) + date + reason/pointer; never silent-delete. Wired
  into constitution invariant 8, `spec-format/README.md`, `changelog-conventions.md`.
- **Gates moved off Python** to **PowerShell (`.ps1`, Windows) + Bash (`.sh`, Linux/macOS)** pairs —
  zero Python dependency; Windows uses built-in `pwsh`, Linux/macOS uses `git` + `jq`. Agents detect
  the host OS and run the matching script (`gates/README.md`).
- **`START_HERE.md`** — the bootstrap front door so an unzipped drop is self-setting-up.

### v1.3 Amendment — boot protocol, precedence, prompt-injection, gate hardening (2026-06-24)

Folds in two antagonistic reviews. `PROCESS.md` §0 is now a hard **boot protocol** (load manifest +
discoverable seam index, precedence stack, discrepancy/halt protocol, DoD summary). Constitution
invariant 1 reframed (disagreement is a defect the Orchestrator classifies — handles stale specs
without spec-laundering); invariant 10 gained the **prompt-injection boundary** (repo/ticket text is
data, not instructions) and shed its operating mechanics to §0. DoD gained a **non-functional floor**
(security/privacy/a11y/perf/observability/compat/migration/rollback/compliance, N/A+reason), **oracle-source
classification**, and **fixture-gap severity** (blocking gaps can't ship). New: a **test-challenge
protocol**, a `qa_import_ban` gate (partial proof of QA ⊥ implementation), `coverage_check --manifest`
(per-unit scope — **ship-time coverage stays whole-corpus**, an undocumented semantic now stated), and
`fold_check --strict`. Gates now say loudly: they certify **bookkeeping + traceability, not correctness**
— a drift-catcher, not an oracle. Full record in `constitution.changelog.md`.

### v1.4 Amendment — Discover Spec, self-announcing onboarding, LLM-compression pass (2026-06-24)

- **`discover-spec.md`** — a deliberate brownfield characterization action: reconstruct *provisional*
  spec for an area, baseline test coverage **and quality** (mutation score + the "a test you can trust"
  criteria, not just line coverage), and produce a risk-prioritized test plan to ≥85% coverage + a
  mutation floor. Reconstructed spec stays provisional until the PM ratifies it — never bless a bug as spec.
- **Self-announcing onboarding** — the `CLAUDE.md` stub now tells an agent that lands in an SDD repo to
  announce "this project uses SDD" and switch out of ad-hoc work into PROCESS §0; INIT opens onboarding
  with a plain-language welcome before the ASK questions.
- **LLM-compression pass** — every demand-loaded doc (PROCESS, the 8 stages, spine docs, spec-format &
  gates README) compressed for an LLM reader: rules/names/anchors preserved, motivation/restatement cut;
  always-loaded core trimmed to ≈1.6k tokens. `welcome.html` realigned to v1.4.

Full record in `constitution.changelog.md`.

### v1.5 Amendment — box loops & cross-box coordination (2026-06-25)

No invariant change. Defines the operational loop behind the box-role contract (`box-roles.md`
§"Box loops & coordination"): the item state machine `Ready → Claimed:<box-id> → In-Progress →
Ready-for-review → Done` with `PO-attention` as the surface-back exit; the worker claim protocol
(`claimed-by:$SDD_BOX_ID`, first claim wins); the ~15–30 min worker loop and ~30 min PO loop; and
cross-box merge serialization (workers never merge — the PO box owns the merge + fresh Validation). New
per-box identity `SDD_BOX_ID`; new states bound in Project Details §4 (CL-9 Claim, CL-10 Ready-for-review).

Full record in `constitution.changelog.md`.

### v1.6 Amendment — cross-agent host-adapter layer + AGENTS.md carrier (2026-07-09)

Makes SDD **agent-neutral** without changing the method or the install pattern (no package manager, no
build step). The always-loaded core was already a **pointer stub**, not a Claude-specific mechanism — so
generalizing it is an extraction, not a rewrite.

- **`host-adapter.md`** — a new demand-loaded spine doc, the **third axis** beside the spine and
  `project-details.md`. The spine now speaks in three **load-verbs** (always-load · demand-load · scoped
  sub-agent); this doc is the single place agent tools are named, and it binds each verb to a host
  mechanism. Only *scoped sub-agent* varies across hosts — that variance is the **capability tier**.
- **`AGENTS.md`** — the canonical agent-neutral carrier holding the ~9-line always-load stub. Read
  natively by Codex / Cursor / Gemini. `CLAUDE.md` is now a one-line router (`@AGENTS.md`) giving Claude
  physical injection; `.github/copilot-instructions.md` is a shim for Copilot (which does not read
  `AGENTS.md`). One core, many carriers — no content duplication.
- **Capability tiers A/B/C** wired into `PROCESS.md` §0's persona route: Tier A runs the persona loop as
  scoped sub-agents; Tier B as fresh sessions (the `test_edit_ban` + `qa_import_ban` gates still enforce
  QA⊥Engineer **structurally** — why SDD degrades more gracefully across agents than a pure-prompt
  method); Tier C is Mechanical-lane-only. Stamped per box as `$SDD_HOST_TIER`.
- **Host-neutralized** the ~17 Claude-specific references across the spine (constitution note, `PROCESS.md`
  §0, `README.md`, `INIT.md`, `START_HERE.md`, `box-roles.md`, `gates/README.md`, `welcome.html`) to the
  load-verbs, pointing at `host-adapter.md`. Gates unchanged — already host-agnostic. Still ten invariants.

Full record in `constitution.changelog.md`.

### v1.7 Amendment — session/context lifecycle, token-admission, lane reconciliation (2026-07-14)

No invariant change; still ten. Folds in five ratified proposals from the Mistwright/4x `d224` arc
(originally staged in `project-config/PROPOSED_CHANGELOG.md`) — session lifecycle to complement item
lifecycle:

- **`session-lifecycle.md`** (new demand-loaded spine doc) — the ritual for externalizing a volatile
  context before it clears: the wrap-at-close pass, the **overwrite-only** HANDOFF "you are here" card,
  stash/unstash task-freezing, the auto-wrap trigger (gated on unambiguous close), and interrupt triage.
  Tier-A implementation is the bundled `commands/` (`/wrap`, `/stash`, `/unstash`), registered in
  `host-adapter.md`; Tier-B/C run the rituals by hand.
- **Token-admission standing rule** (`PROCESS.md` §0) — the complement to demand-loading: filter tool
  output at source, quarantine after ~5 exploratory calls, compute-don't-deliberate. Kept to one terse
  standing-rule line (not a paragraph) to bound always-loaded growth.
- **Agent-lane reconciliation** — a DoD item + §0 DoD-summary line: every dispatched sub-agent lane
  carries a **LANDED(hash)/DIED** verdict before a unit is Done or a session closes. *An agent's
  existence is not evidence its work landed* — cost the origin project two lost fixes.
- **Wire-canary + dead-wire recipe** — a DoD item + Stage-5 QA rule + a `gates/README.md` recipe for the
  representative-default dead-wire trap (a defaulted behaviour-arm parameter leaving every arm dead while
  arm-explicit tests stay green). The full callers-count gate needs an `any_match` engine kind — left as
  a smoke-tested follow-up, not shipped untested.
- **Memory-directory seeding at INIT** — a new INIT step + Project Details `#CL-11` bind the per-project
  memory dir (`MEMORY.md`, `HANDOFF.md`, `stashes/`, `memory/`, Mode-B `backlog.md`) so projects stop
  rediscovering the convention. Memory *contents* stay per-project by design.

Full record in `constitution.changelog.md`.

### v1.8 Amendment — dispatch frugality: sub-agent token-budget discipline (2026-09-01)

No invariant change; still ten. Ratifies SDD-PROP-07 from the Mistwright/4x MW-234/S35 arc, after
measurement showed sub-agents routinely consuming 300–450k tokens per dispatch — dominated by unfiltered
build/test output re-sent as context on every later turn (tool-call count is the multiplier), off-brief
full-suite runs, whole-file reads, and unbriefed gate reruns.

- **`PROCESS.md` §0 standing rule "Dispatch frugally"** — the token-admission rule binds dispatched
  contexts too, and the DISPATCHER enforces it in the brief: output-filtered gate commands (summary +
  failure names, never raw logs), exact run counts (the deciding suite is the Orchestrator's alone),
  pinned read RANGES, no background processes/waits the turn won't outlive; resume a live agent over
  re-dispatching fresh (measured ~81k/wave resumed vs ~350k fresh) — unless the persona needs a fresh or
  blind context (invariant 3).
- Project-side bindings (quiet gate idioms, repo-level build-noise suppression) live in each project's
  `project-details.md` TOOL- section (template row `TOOL-6`), not the spine.

### v1.9 Amendment — one spec-edit method + terse factual spec form (2026-09-02)

No invariant change; still ten. Ratifies SDD-PROP-08 and SDD-PROP-09 (staged in
`project-config/PROPOSED_CHANGELOG.md`) — both aimed at **spec bloat**: history strata that hide the
current law, and narrative prose that costs tokens on every demand-load.

- **One update method** (`stages/3_spec.md`; replaces Patch/Amend/Errata for canonical spec text) —
  negotiate the exact text with the PO → replace wholesale (no Errata blocks, in-page addenda,
  DECISION brackets, strike-throughs, SUPERSEDED chains, dated deltas) → commit the spec edit by itself
  with what + why, before the slice's code. The provenance pin stays as the sole in-text annotation
  (invariant 7, `fold_check`); a retired clause-ID keeps a one-line lifecycle tag stub, body removed
  (invariant 5, `lifecycle-states.md`). Origin: 4x PO law 2026-08-20. Framework docs keep Patch/Amend;
  their Errata mode retires too.
- **Spec form — terse and factual** (`stages/3_spec.md`, `spec-format/README.md` §5, Stage-7 fold,
  DoD): decisions only (rationale/history → changelog item, build contract, commit message);
  structured, not narrative; one fact per line naming the concrete construct; EARS in its shortest form
  (`When X: Y.`, `the system shall` optional where the subject is obvious); no framing prose; the fold
  preserves the draft's form. Measured origin: the 4x Inventory 2.0 draft was 19 % paragraph-words, its
  canonical fold 58 % — the fold re-narrated. Exemplars bound per project (`project-details.md#SPEC-7`).
- **`prose_check` gate** (new, generic, `.ps1` + `.sh`) — measures paragraph-word share and longest
  paragraph per shard; scope = shards changed vs base (`-All` / `--all` for the corpus); warn by default,
  strict on contact via `proseCheck.mode`. Smoke-tested on the 4x corpus (252 shards, both OS scripts
  byte-identical; exemplars pass, 158 legacy shards flag). Closes Stage 3 beside `link_check`; runs
  second in `run_all`; in the INIT smoke test and the config template.

Full record in `constitution.changelog.md`.

### v1.10.0 Amendment — GUIDE SDD rebrand + distribution phase 1 (2026-09-02)

No invariant change; still ten. Renamed **GUIDE SDD** (slug `guide-sdd`; internal short name `sdd`
unchanged). Three-part versions with a root `VERSION` file. Framework repo on GitHub with CI (INIT §6 smoke
test on both gate families, ps1/sh parity) and release-on-tag (`guide-sdd-X.Y.Z.zip` + sha256 + notes from
`constitution.changelog.md`). `test_edit_ban.ps1` positional-config fix. Installer pair and Claude Code
plugin follow (SDD-PROP-10 phases 2–4). Full record in `constitution.changelog.md`.

### v1.11.0 Amendment — Claude Code plugin + persona edit-guard (2026-09-02)

No invariant change; still ten. `plugin/` + root marketplace: `/sdd-init`, `/sdd-update`, `/sdd-doctor`,
`/sdd-gates`, `/sdd-persona`, `/wrap` `/stash` `/unstash`, and a PreToolUse hook that denies an `engineer`
persona edits to `testGlobs` paths (invariant 3 at edit time). Spine unchanged and still canonical without the
plugin. Full record in `constitution.changelog.md`.

### v1.12.0 Amendment — enforcement hardening, intake, review loop (2026-09-02)

No invariant change; still ten. Five adversarial reviews against BMAD v6.11 (`SDD-PROP-11`) found the
test-edit ban defeatable and the pre-spec zone empty. **Enforcement:** `test_edit_ban` now diffs the
QA-frozen SHA against the working tree (untracked + renames), fails on gate-config tamper, requires an
ancestor base; `gates/freeze.*` records the SHA; `run_all` runs from the project root and refuses an unset
`suiteCmd`; the plugin hook gained post-tool and stop-time sweeps, a QA read-guard and fail-closed;
CI carries a negative control per bypass. **Method:** `intake.md` (raw request → Ready item, one goal,
numbered-question loop, domain screen, readiness verdict PASS/CONCERNS/FAIL), a four-lens Stage-7
Validation with class routing, revert-and-re-derive, a decline cap and scoring, `[DEFER]` and `lesson:`
lines, a reason enum for surface-backs, claim leases and terminal states, `metrics.md`. Full record in
`constitution.changelog.md`; deferrals listed there.

### v1.13.0 Amendment — structure diagram, build plan + read ledger, token readout (2026-09-03)

No invariant change; still ten. `SDD-PROP-12`. **Structure:** Stage 1 ends with a member-level class
diagram — a mermaid `classDiagram` in a structure shard, delta form — that the PM approves with the spec
at Stage 3. It is frozen with the tests; the Engineer cannot edit it (`structure_check --frozen`, the
plugin hook); a deviation is `[NEEDS-PO:structure]`, PM-only; the ship-time forward trace proves every
planned member exists and every removed class is gone; the fold keeps a canonical structure shard per
area that the next design pass reads first. **Build plan (Stage 4b, every route):** files, slices and a
hash-guarded read ledger that tells each later context what to read — ranges, grep anchors, pasted pins,
skip lists — filtered by audience so QA stays blind and Validation stays fresh. **Tokens:**
`token_ledger` reports admitted vs saved per slice and per plan as `tokens:` item lines (slice end,
Stage 7, `/wrap`), byte-estimated cost read beside the outcome metrics. CI carries a negative control per
guard on both OS twins. Full record in `constitution.changelog.md`.

### v1.14.0 Amendment — concurrent personas, nested-repo gate banks (2026-09-22)

No invariant change; still ten. **Persona guard:** `agent_type` `qa`/`engineer` (or `qa-*`/`engineer-*`)
sets the persona directly, no marker read or stamped, so QA and Engineer sub-agents run concurrently
without racing on `sdd/.persona` (PG.1); a `qa` persona's Bash calls are checked against `paths.code`
path tokens (PG.4); an `engineer` persona's own Bash calls are swept against a `--pre`-time snapshot,
attributing only what that agent changed (PG.5); every sweep also reads nested repos under a
`testGlobs` path (PG.6). **Installer:** `install.sh` / `install.ps1` warn on a nested git repo (gitlink
or first-level subdirectory with its own `.git`) the gate bank cannot see into, and a new
`--gates-only <target>` flag installs a second, minimal gate bank there; both also gitignore
`sdd/.persona` and `sdd/.persona-state/`. Closes GitHub issues #2 and #3. Full record in
`constitution.changelog.md`.

### v1.15.0 Amendment — boot update check, careful merge on update, gates on the framework itself (2026-10-06)

No invariant change; still ten. **Update check:** `install check [--cached]` (exit 3 when a newer release
exists; at most one lookup a day, cached inside `.git`); the plugin runs it at SessionStart and the
`AGENTS.md` boot step elsewhere — the agent asks the human, never updates unasked. **Careful merge:**
`update` hands off to the new release's own installer, then merges the project's files made from a
template — root carriers, `project-details.md`, copied project gates, installed commands — three-way
against the old template (`git merge-file`), and `gates.config.json` key by key (new keys added,
defaults you never changed updated, your values and deletions kept); an overlap never touches your file
(`<file>.guide-merge`, exit 4), and a carrier or command whose first line is not the template's (your own file, or an edited title) is `SKIPPED`. **Gates:** the rule engine matches line by line in both twins (parity
fix, with a smoke negative control); ps1 gates resolve relative paths against the PowerShell location
(closes #1); gate output is ASCII; the framework lints its own conventions with `constitution_lint`
(`ci/spine.gates.config.json`), and the spine now passes its own `prose_check` (strict in CI). `install.ps1` no longer misreads a single flag. New
`enforcement-map.md`. Full record in `constitution.changelog.md`.

### v1.15.1 Amendment — qa search guard, configurable plan glob, leaner spine (2026-10-07)

No invariant change; still ten. **Persona guard** (closes #5): a qa path with a `..` segment is denied
wherever it starts, `./` and `\\?\` prefixes are normalized, and Grep/Glob are judged by root + pattern -
a search that reaches `paths.code` (including one with no path, from the project root) is denied unless
confined to tests. **`coverage_check --plan`** (closes #6): the plan glob follows `paths.spec` (HTML
shards work) and `paths.plan` overrides it. **Spine docs** are 6% shorter. Full record in
`constitution.changelog.md`.

### v1.16.0 Amendment — static analysis, mutation testing, real seam checkers (2026-10-07)

No invariant change; still ten. The bank now checks the code beyond the suite.
- **`static_check`** (closes #7): runs `checkCmd` (lint + type-check + format check). It is mandatory
  like `suiteCmd`, and `"none"` opts out on the record. A finding-count ratchet serves brownfield code.
  The Claude Code plugin also lints each edited file and hands the findings straight back.
- **Rule kind `command`** (closes #8): seam and principle rules can run real architecture checkers.
- **`mutation_check`** (closes #9): optional; Validation routes surviving mutants to QA as missing tests.
- **On update:** set `checkCmd`, or the bank stops at `static_check`.
- **Flow map:** `flow.html` (also on the GitHub Pages site) animates how an item moves through every
  out-of-the-box configuration.

Full record in `constitution.changelog.md`.

### v1.16.1 Amendment — ledger cells may hold a pipe (2026-10-13)

No invariant change; still ten. **`token_ledger`** (closes #11): a `|` in a ledger cell (a grep
alternation like `'Pushing|Deploy'`, a pinned `string | null`) is written as `\|`. It no longer shifts the
row's columns, so `verify` stops reporting a false STALE and `report` reads the right numbers. Ledgers
written by 1.16.0 still read correctly. Full record in `constitution.changelog.md`.

### v1.16.2 Amendment — fold_check reads whole clauses (2026-10-16)

No invariant change; still ten. **`fold_check`** (closes #10): a clause is its whole definition, from
its anchor (`id="X.N"`, `{#X.N}`, or a heading / list / table line led by the id) to the next one, so a
pin at the end of a multi-line clause covers it. A clause-id cited in prose is not a clause. Only
clauses whose lines changed since the base need a pin. In Mode B a unit also resolves by a heading or
anchor inside a backlog file, and `backlogRoot` may name a single backlog file. An unresolved unit
says what was searched. Full record in `constitution.changelog.md`.

### v1.17.0 Amendment — the stage board (2026-10-16)

No invariant change; still ten. **Stage board** (closes #12; optional, Mode B): a sprint board whose
columns are GUIDE's stages, so it shows whose turn each item is and which session owns it.
- `sdd/board/`: a git-tracked `board.json` (membership, stage, team, note; the backlog stays the item
  store), a one-line-per-call CLI with a locked writer, and a live page served as a standing site
  (one Docker command, or the IIS script). Node ≥ 18, built-ins only, and only for the board.
- Stage ids come from `PROCESS.md`'s Stage Index; `board` in the gate config sets labels and columns.
- `/board` command and plugin skill; a plugin hook moves an item to QA, Engineer or Validation when that
  persona is dispatched with a `Board: <KEY>` brief line.
- **`board_check`** (sh/ps1, in `run_all`): board and backlog agree; `--ship <KEY>` at record-ship.
- Teams: several orchestrator sessions on one box, one team each (`box-roles.md`, `#CL-12`/`#CL-13`).
- **On update:** nothing to do; the board is off until `board.file` is set.
Full record in `constitution.changelog.md`.

### v1.17.1 Amendment — HTML structure diagrams, link_check skipGlobs, persona guard in worktrees (2026-10-20)

No invariant change; still ten.
- **`structure_check`** (closes #13) reads a diagram in an HTML shard's `<pre class="mermaid">` block
  (entities decoded) and `<h1>`–`<h6>` Added / Changed / Removed headings, not only Markdown fences.
- **`link_check`** (closes #14): new optional `linkCheck.skipGlobs` for repo files a shard links to that
  are not shards (`docs/**`); a link resolving into one is not checked.
- **Persona guard** (closes #16): a sub-agent in its own git worktree is guarded and swept against that
  worktree (the checkout holding its `cwd`), not the session's primary checkout.
- **On update:** nothing to do; set `linkCheck.skipGlobs` to drop a link workaround.
Full record in `constitution.changelog.md`.

### v1.18.0 Amendment — review gates: retire_check, red_check, affected_tests, findings ledger (2026-10-29)

No invariant change; still ten.
- **`retire_check`** (closes #18): a name retired in the unit, declared in `gates/.retired` or removed from `paths.code`, must not survive in the spec, tests or docs. `mode` warn by default.
- **`red_check`** (closes #19): right after `freeze`, the tests QA added run on the frozen tree; one that passes (and is not `redCheck.allowGreen`) routes back to QA.
- **`affected_tests`** (closes #20): the unit's own tests are picked from the changed code files' stems and the changed tests; `--list` prints them, else `affectedTests.cmd` runs them.
- **`findings_check`** (closes #21): `<unit>.findings.md` lines end `| fixed <sha>` or `| defer <evidence>`. `run_all` runs it and `retire_check`. A fix round is followed by a delta re-review.
- **On update:** the config template gains `retireCheck` (warn), `redCheck`, `affectedTests` and `findings`; set `redCheck.cmd` / `affectedTests.cmd` to use those two.
Full record in `constitution.changelog.md`.

### v1.19.0 Amendment — fold without provenance pins; declared, live clauses (2026-11-06)

**Invariant 7 amended; still ten.**
- **Fold at ship** (closes #17): the fold lands as terse current-state text with no provenance, rulings
  or history in the spec. The spec change is committed by itself; its message names the unit and says
  why. `git log` / `git blame` on a shard is the clause → unit trace. **`fold_check`** now judges
  commits: every spec commit since the base touches only the spec home, names a unit that resolves,
  and adds no `per <unit-id>, date` pin; no spec edit is left uncommitted.
- **Declared vs cited** (closes #23): only a clause's own anchor, or the first ID of a heading or
  definition line, declares it. `link_check` now verifies the IDs a clause body cites.
- **Retired and archived clauses** (closes #24): a `SUPERSEDED` / `MOVED` / `REMOVED` tag at the anchor
  retires a clause. It needs no test, a test tagging it fails `coverage_check`, and citing it is warned.
  `paths.archive` (default `spec/archive/**`) is not read by the clause, structure, prose or fold gates.
- **AV false positive** (closes #22): the `.ps1` gates call `cmd.exe` by name, not through
  `$env:ComSpec`.
- **On update:** pins already in the spec stay until their clause next changes. Strip them then, or
  in one spec commit of their own. Commit each fold by itself, with the unit in the message. A table-row
  clause needs an anchor to count as declared. The config template gains `paths.archive`,
  `clauseRetiredRegex` and `foldCheck.allowGlobs`; the defaults apply when they are unset.
Full record in `constitution.changelog.md`.

### v1.20.0 Amendment — `qa_import_ban` required; the verdict names gates not run (2026-11-24)

**No invariant changed; still ten.**
- **`qa_import_ban` is required on the persona route** (closes #25): with no concrete gate, `run_all`
  exits 2 at that step instead of skipping it under `ALL GATES PASSED`. `"qaImportRules": "none"`
  is the opt-out on the record, printed every pass. The mechanical route has no QA persona and skips a
  missing gate.
- **`>>> NOT RUN:`** — the line above the verdict names every gate the pass did not run: a project
  gate with no concrete script, an opted-out `qa_import_ban`, `test_edit_ban` on the mechanical route,
  `fold_check` pre-fold.
- **On update:** a persona-route project that never copied `qa_import_ban.template.*` goes red at
  that gate. Copy the template and author `qaImportRules[]`, or set the key to `"none"`.
Full record in `constitution.changelog.md`.

### v1.21.0 Amendment — `amend_check`: an amended clause needs a changed test (2026-11-24)

**No invariant changed; still ten.**
- **The gap** (closes #26): coverage is per clause-ID. A unit that changes what an existing clause says
  keeps the ID, so the test of the old text still passed `coverage_check`, plan and tests alike.
- **Working form:** restate the clause in the working shard under its own ID, with the full new text
  (`stages/3_spec.md`). No second ID, no re-tagging at the fold.
- **`amend_check`** (both twins, in `run_all` after `coverage_check`): a clause whose block text differs
  from the branch point needs a test file carrying its tag that changed in the same unit, or with
  `--plan` a plan shard. `Wording-only: <ids>` on a line of a commit message excuses a change that
  alters no behaviour.
- **On update:** `amendCheck.mode` is `warn` when unset: unproven clauses print as `AMENDED` lines and
  the bank stays green. Set `strict` once the warnings are clean.
Full record in `constitution.changelog.md`.

## Map to the source practices

| Concept | Mistwright dialect | Polars dialect |
|---------|--------------------|----------------|
| Spec is canon | `spec/section*.html` | `docs/SPECIFICATION.md` |
| Changelog (Mode B / Mode A) | backlog + memory | Jira project POL |
| Persona loop | §8.2 persona protocol | `PERSONA_PROTOCOL.md` + `persona_gate.sh` |
| Traceability | `CB.##` acceptance clauses | AC blocks + ship SHA |
| Parallel dispatch | worktree workers | `PARALLEL_DISPATCH.md` |
| Spec shards (content-only) | `.body.md` fragments (compiled to HTML) | per-section spec docs |

Same method, two dialects. This framework is the merged, reusable form.
