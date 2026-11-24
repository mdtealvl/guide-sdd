<!-- Enforcement map. Loadable in isolation. Read when choosing how a new check should be enforced, or to see the whole flow at once. Not a stage file: no stage loads it. -->

# Enforcement map — every check, in order, and why it is the kind it is

GUIDE enforces its rules through five kinds of check; each point in the flow uses the cheapest kind
that can prove (or catch) what it guards. Below: every check from install to ship, its kind, and why.
Commands and flags: `gates/README.md`; stage rules: `stages/`.

## The five kinds

| Kind | Where | What it is | Use it when |
|---|---|---|---|
| **Gate** | `gates/*.ps1` + `*.sh` | Exit-code check over the project tree. One flat config (`gates.config.json`), ps1/sh twins with identical output; closes a stage; runs in the target repo's CI (`ci/target-ci.template.yml`). | The claim is a **structural fact about the project tree** that must hold at a stage boundary, on every box and OS, re-runnable by CI. |
| **Gate helper** | `gates/freeze.*`, `gates/token_ledger.*`, `gates/run_all.*` | Same family, but records state or orchestrates gates instead of judging the tree. | A gate needs an input recorded at a known moment (the frozen SHA, a read ledger), or gates must run as one fail-fast bank. |
| **Hook** | `plugin/hooks/persona-guard.sh`; `static-feedback.sh`; `update-check.sh` (Claude Code plugin) | persona-guard: a write-time tripwire around each agent tool call. static-feedback: lint findings on the file just written, handed back at once. update-check: a SessionStart notifier that never blocks. | Stopping a mistake **as it happens** is worth a lot, but proof can wait for a gate. A hook is never the proof: it exists only on Tier A hosts with the plugin. |
| **Script** | `install.*`, `ci/*`, inline workflow steps | Operates on the **framework or the install**, not a project's work. | The subject is the spine itself (version stamps, twin parity, installer copies, manifest drift), or the check compares two files / runs the gates against fixtures. A gate cannot test the gates. |
| **Human / Validation** | PM approvals, fresh Validation (Stage 7) | Judgement against spec and intent. | The question is "is this right?", not "is this present?". **Gates certify bookkeeping and traceability, never correctness.** |

Decision rule for a new check:
- About the project tree, must hold at a stage boundary ⇒ a gate (generic if every project needs it; a
  `constitutionRules` / `seamRules` / `qaImportRules` row if it is one project's rule).
- Must fire during the edit ⇒ add a hook pass **and** keep the gate.
- Subject is the framework or the install ⇒ a script.
- Needs judgement ⇒ Validation.

## The flow

```mermaid
flowchart LR
  I[Install + INIT] --> S0[0 Triage] --> S1[1 Design] --> S2[2 Recon] --> S3[3 Spec]
  S3 --> S4[4 Test plan] --> S4b[4b Build plan] --> S5[5 QA] --> S6[6 Engineer] --> S7[7 Ship + fold]
  S7 --> CI[Target CI]
  classDef human fill:#f6e7c8,stroke:#b8862b
  classDef gate fill:#d7ecd9,stroke:#3f8a4a
  class S0,S1,S2 human
  class S3,S4,S4b,S5,S6,S7,CI gate
```

Green boxes close on a gate; amber boxes close on a recorded human decision.

### Setup — install and INIT

| Check | Kind | Why this kind |
|---|---|---|
| Boot update check — `install.* check --cached` (the plugin's SessionStart hook on Claude Code; the `AGENTS.md` boot step elsewhere); a newer release → the agent asks the human before other work | Script (+ hook on Tier A) | Its subject is the install's version. The hook only *delivers* the result; the human decides. |
| `install.* install` / `update` — copies the spine, writes `sdd/.sdd-manifest.json`, refuses a dirty tree or a locally edited spine file; `update` hands off to the new release's installer | Script | Its subject is the install. Runs once per install or update. |
| `update` merge — template-made project files (carriers, `project-details.md`, copied project gates, commands) three-way against the old template; `gates.config.json` key by key, your values win; a conflict leaves your file untouched (`.guide-merge`, exit 4) | Script + human | Merging is mechanical; **resolving** an overlap is judgement, so the script stops and the human decides. |
| Nested-repo `WARN` (gitlink or subdirectory with its own `.git`) | Script | The gate bank cannot see inside a nested repo, so the installer flags it. Fix: a second bank (`--gates-only`). |
| `install.* doctor` / `/sdd-doctor` — spine files vs the manifest | Script | Manifest drift is about the install. Run it before trusting the gates. |
| INIT §6 smoke test — a demo clause, a tagged test, `run_all` green, then two negative controls (a clause with no test must fail `coverage_check`; an uncommitted test edit must fail `test_edit_ban`) | Gate | Proves the bank works **on this box and OS** before real work trusts it, using the real gates on a throwaway fixture. |

### Stages 0–2 — no script gate

| Stage | Closes on | Why no gate |
|---|---|---|
| 0 Triage | Routing decision + shard manifest recorded on the item | Right-sizing is judgement; later gates read the record. |
| 1 Design (persona route) | PM approves design prose + draft structure diagram | The diagram's *content* is a design decision; its *form* is gated at Stage 3. |
| 2 Recon (persona route) | Viability recorded | Viability needs a person or the Orchestrator. |

### Stage 3 — Spec

| Check | Kind | Why this kind |
|---|---|---|
| `link_check` — every cross-ref resolves to a real anchor or shard | Gate | A broken reference is a structural fact: cheap, deterministic, the same on every box. |
| `prose_check` — paragraph share and longest paragraph per shard (warn, strict or off) | Gate | Spec form (SDD-PROP-09) is measurable. Mode is per project, because the heuristic can misfire (e.g. on HTML-heavy shards). |
| `structure_check --plan` — every structure shard is member-level | Gate | Member-level form is countable; the PM's approval covers the content. |
| PM approves the spec diff and the structure shard | Human | Whether the spec says the right thing is judgement. Last gate before any test or code. |

### Stage 4 / 4b — Test plan and build plan

| Check | Kind | Why this kind |
|---|---|---|
| `coverage_check --plan` — every clause has a planned scenario | Gate | Traceability is set membership over the spec and the plan. |
| `structure_check --plan` | Gate | Re-checked because the build plan reads the structure shard. |
| `token_ledger add` / `verify` / `report` — hash-stamped read ledger | Gate helper | Records what each later context may read and flags STALE rows. A ledger, not a verdict. |

### Stage 5 — QA (persona route)

| Check | Kind | Why this kind |
|---|---|---|
| `qa` persona read guard — no Read/Grep/Glob or Bash path under `paths.code`, except QA's own `testGlobs` files | Hook | Blindness has to hold *while* QA works; afterwards nothing can prove what QA read. Tier A with the plugin only. |
| `qa_import_ban` — QA tests import no production internals | Gate (project rules) | The structural half of QA blindness, provable from the test files on any host. Required on the persona route: `run_all` exits 2 without the concrete gate, unless `"qaImportRules": "none"` opts out on the record. Fails with no rules, so it cannot pass silently. |
| `coverage_check` — every clause has at least one tagged test | Gate | Tags are text; coverage is set membership. |
| Suite runs red as expected; tests compile | Human (Orchestrator) | "Red for the right reason" needs reading the failures. |
| `red_check` — the tests QA added or changed are red on the frozen tree (optional) | Gate | Red-first was required and never verified: a test that passes without the implementation freezes and reaches Validation. One run of the new tests routes it to QA. |
| `freeze` — records the QA-frozen SHA in `gates/.frozen` and prints the `frozen:` line | Gate helper | Every later edit-ban check needs a base fixed at this moment. The `frozen:` line on the item is authoritative; the file is a mirror. |

### Stage 6 — Engineer (persona route)

| Check | Kind | Why this kind |
|---|---|---|
| `engineer` persona edit guard — no edits to tests, the structure diagram, the gate bank or markers; tree swept after each Bash call and edit tool, and at turn end | Hook | Catches the edit as it happens, so the Engineer reverts before building on it. Only a tripwire: Tier B/C hosts have no hook. |
| `test_edit_ban <frozen-sha>` — no test, runner config, gate script or gate config differs from the frozen SHA (working tree, untracked, renames) | Gate | **The proof** of QA ⊥ Engineer, on every tier: it reads git, not the agent. |
| `structure_check --frozen` — the approved diagram did not move | Gate | As the edit ban, for the structure shard. A deviation is `[NEEDS-PO:structure]`, never an edit. |
| Per-edit lint feedback — `staticCheck.fileCmd` on each file the agent writes, findings returned at once | Hook | The fastest loop: the agent fixes a finding while the file is in context. Never the proof; `static_check` is. |
| `static_check` — `checkCmd` passes, or findings stay at or under the ratchet baseline | Gate | Static analysis catches what no test was written for. Unset `checkCmd` is exit 2; `"none"` is an opt-out on the record. |
| `amend_check` — an amended clause has a test (or planned scenario) changed in the same unit | Gate | Coverage is per clause-ID, so a changed clause stays "covered" by the test of its old text. The amendment is a diff of the clause's block against the branch point: text a script compares. `warn` by default. |
| `retire_check` — no retired name survives in the spec, tests or docs | Gate | A retired name left in a table cell or test title is text a regex finds; Validation should not spend a round on it. |
| `affected_tests` — the unit's own tests, picked from changed code and test files | Gate helper | "Own tests" under-selected when left to judgment. The key is a file stem and a whole-word hit: text, not opinion. |
| `suite_green` — `suiteCmd` exits 0 | Gate | The suite is the project's own oracle. An unset `suiteCmd` is exit 2, never a skip. |

### Stage 7 — Ship and fold

| Check | Kind | Why this kind |
|---|---|---|
| `run_all --pre-fold` — link → prose → coverage → amend_check → test_edit_ban\* → structure → static → retire_check → suite → constitution_lint† → seam_conformance† → qa_import_ban† → board_check → mutation‡ → findings_check (fold_check skipped) | Gate helper running gates | One fail-fast bank, so nothing is forgotten. \*Persona route only. †Only when the project copied the template and wrote rules; `qa_import_ban` is required on the persona route (missing ⇒ exit 2; `"none"` opts out on the record). Every gate not run is named on a `>>> NOT RUN:` line above the verdict. ‡Only when `mutation.cmd` is set. |
| `constitution_lint` / `seam_conformance` — the project's own principles and seams | Gate (project rules) | Project rules as rows: regex over the tree, or `kind: command` to run a real architecture checker. One engine, no per-project script edits. |
| `board_check` — the stage board and the Mode B backlog agree (optional; `--ship <KEY>` at record-ship) | Gate | A second store drifts within a day; `board.mjs done` closes both in one run and the gate catches every other path. |
| `mutation_check` — the suite kills enough planted faults (optional) | Gate | Red-first proves tests fail without code, not that they catch wrong code. Survivors in changed code are Validation findings, class `test`, routed to QA. |
| `findings_check` — every Validation finding ends `fixed <sha>` or `defer <evidence>` | Gate | "Accepted" in-range findings shipped because nothing read the dispositions. A line grammar does. |
| Fresh Validation — four lenses, one verdict, against the full diff, spec, structure shard and constitution | Human / Validation | **Green is necessary, not sufficient.** A context that did not build the thing checks intent. |
| Classify and route Validation's findings (spec / code / test / ...), decline cap 3 | Human (Orchestrator) | Which layer is wrong is judgement; the routing table makes it repeatable. |
| Fold, committed by itself, then authoritative `run_all` (post-fold) — adds `fold_check`: every spec commit since the base touches only the spec home, names a resolving unit and adds no provenance pin; no spec edit uncommitted; suite re-run | Gate | The fold commit is the provenance and exists only after the fold — hence two passes. |
| Merge | Human (Orchestrator) | One serialized merge to trunk, owned by a person or the Orchestrator. |

### After ship — target CI

| Check | Kind | Why this kind |
|---|---|---|
| `ci/target-ci.template.yml` — `run_all --strict` on every PR (`--mechanical` with no `.frozen`) | Gate | Gate verdicts matter only if something runs them; branch protection should require this job. Reviewers compare `gates/.frozen` with the item's `frozen:` line. |

## The framework repo's own checks

These guard GUIDE itself. They are scripts because their subject is the spine or because they test the
gates. `ci/` is never installed into a target repo.

| Check | Runs in | Kind | Why this kind |
|---|---|---|---|
| `ci/version_check.sh` — VERSION = README header = changelog tail = plugin.json (= tag on release) | ci, release | Script | Framework release metadata; no project gate has this subject. |
| `ci/smoke.sh --compare` — the INIT §6 smoke plus a negative control per known bypass, sh gates with ps1 output compared | ci (ubuntu), release | Script | Tests the gates. A gate cannot test itself. |
| `ci/smoke.ps1` — the same on the ps1 gates | ci (windows) | Script | Proves the Windows family on a Windows runner. |
| `ci/hook_test.sh` — persona guard cases (PG.1–PG.10) | ci (ubuntu) | Script | Tests the hook against synthetic tool calls. |
| `ci/install_test.sh` — the update check, its cache and the SessionStart hook; `update`'s handoff and careful merge (refresh, three-way merge, conflict left untouched, config key by key); both installer twins, merged files compared byte for byte | ci (ubuntu: both twins; windows: ps1) | Script | Tests the installer, whose subject is the install. |
| `constitution_lint` over the spine with `ci/spine.gates.config.json` — no bashisms in `.sh` (Ubuntu `sh` is dash), ASCII-only gate output (`§` excepted), a builtins-only persona guard | ci (ubuntu: sh, strict; windows: ps1) | Gate | Framework conventions are single-file text facts, exactly what project rules are for. Running both twins on real rules also guards rule-engine parity. |
| `prose_check` over the spine (strict), same committed config | ci (ubuntu) | Gate | The spine is held to its own spec form (SDD-PROP-09). Passes since v1.15.0. |
| `cmp install.* plugin/bin/install.*` | ci (ubuntu) | Script | Compares two files; the rule engine checks one file at a time. |
| `claude plugin validate --strict` (plugin + marketplace) | ci (ubuntu) | External tool | The schema belongs to Claude Code. |
| Pages build: `.md` links rewritten, none left relative | pages | Script | Checks the site's build output, not the spine. |
| Release zip: rsync excludes framework-only files, sha256, notes from the changelog | release | Script | Packaging. |

Not run on the spine, by decision: `link_check` (the spine cites files as backticked paths, not links,
so there is almost nothing to check) and the stage gates (`coverage_check`, `test_edit_ban`,
`fold_check`, `structure_check`), which need a spec, tests and code the framework repo lacks.

## Known gaps

- **Persona guard search scoping** on the qa side is a heuristic on the search root and pattern (PG.3c); paths compare case-sensitively.
- **Merge base for carriers placed before v1.15.0.** The three-way merge uses the *current* spine's
  template as the base. A root carrier older than the spine (possible after updates by a pre-1.15
  installer, which never merged) merges against a newer base: your edits are always kept, but template
  lines added in between may be missed. Compare by hand once if in doubt.

Closed in v1.15.0: rule-engine twin parity (line by line, with a smoke negative control), framework
conventions gated (`constitution_lint` over the spine), the spine's gate config committed
(`ci/spine.gates.config.json`), and GitHub issue #1 (ps1 gates reading relative paths against the
process directory).
