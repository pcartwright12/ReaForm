# ReaForm Development Plan

## Current State Summary

### Complete guide · six-card edition · 2026-12-30

Published the 75-page illustrated guide for v2026.12.30.3. It covers the six card families, property connections, the 48-output reference and separate routes for edited Material and unchanged MIDI. Refresh the screenshots and reference when the workbench or output registry changes.

### Musical Material and Property Specification v1 · 2026-12-30

All nine phases completed in order. The versioned material model, taxonomy, definitions, units, dependency rules, hierarchy, port contracts, alignment and origins are documented in docs/musical-material.md. A separate MIDI route preserves original file or native event bytes. No generation algorithm, textbook policy or stored connection format changed.

The generated reference is docs/material-properties.md. Future work includes meter changes and richer voice assignment tools.

### Six-card workbench · 2026-12-30

1. Material projections share an onset-ordered view of notes and paired channel events.
2. Typed property connections are validated at the destination.
3. Generate, Transform and Analyze share the provider and inspector workflow.
4. Follow transformations support supply, required matches and adjustable influence.
5. Visual groups support nested views, boundary connections, template insertion and portable JSON.
6. Numeric controls drive supported parameters. Velocity supports patterns, curves and seeded choices.
7. Source and Output support MIDI file exchange and the REAPER adapter.
8. Library consolidation retains existing operation keys, shortcuts, profiles and connections.

See docs/six-card-workbench.md. Next extend provider-specific mappings and refresh the illustrated manual.

### Generic cards · 2026-12-30

1. Complete. The provider catalog defines defaults and input and output capabilities.
2. Complete. Generate has a selector and a staged change preview.
3. Complete. Required line inputs can be connected after creation. Stored input groups retain order and update modes.
4. Complete. Personal revisions load into the active Ruleset Studio draft.
5. Complete. Shortcuts share the same recipe factory. Existing graph records need no conversion.
6. Complete. Transform, Compose, Relate and Evaluate are available through the operation picker. Evaluation reports travel with card status.

Next verify the new controls visually in REAPER and refresh the illustrated guide. See docs/generic-cards.md for current usage.

### Complete user guide · 2026-12-30

The 46-page relational edition covers the current composition workflow and links related tasks. The earlier illustrated introduction remains available. Refresh captures and navigation when controls change.

### Relational composition · 2026-12-30

The [network walkthrough](docs/relational-networks.md) records the implemented scope and acceptance examples.

- [x] 1. Versioned card networks, typed properties and replay.
- [x] 2. Link records, property locks and a connection inspector.
- [x] 3. Domain-independent finite search, cyclic constraints, costs and conflict reports.
- [x] 4. Three chord qualities, dependent dominants, voice movement and motif evidence.
- [x] 5. Structural contour extraction, motif mapping and four anchor choices.
- [x] 6. Coordinated duet elaboration, solo layers and reduction checks.
- [x] 7. Relationship Studio, document-local templates and two-measurement Ruleset Studio conditions.
- [x] 8. Distinct previews and position-based partial regeneration.
- [x] 9. Section plans, repeats, velocity ramps and MIDI channels.
- [x] 10. Live motif dependencies, row and pulse sources, native REAPER MIDI transaction and recovery checks for both examples.

Further coverage includes unrestricted relationship authoring, broader harmonic domains, more envelope targets, instrument assignment, long-running monitoring and external action testing.

- [x] Refresh every guide screenshot for REAPER theme inheritance, including five annotated Ruleset Studio views.

- [x] Share REAPER colors and theme fonts across Composition, Ruleset Studio, Pipeline and the action GUI. Check native font and background values in all three window contexts.

- [x] Publish a [beginner's PDF guide](docs/ReaForm-User-Guide.pdf) with annotated REAPER captures and a walkthrough of the five Ruleset Studio views.

### Ruleset Studio · 2026-12-28

See the [Ruleset Studio guide](docs/ruleset-studio.md) for editing, persistence and the limits of custom conditions.

- [x] 1. Describe rules and provider capabilities across all 14 generator entries.
- [x] 2. Apply draft policies, declared thresholds and measured conditions to generation and evaluation.
- [x] 3. Save detached revisions and import or export validated JSON.
- [x] 4. Select compatible edits and preview numeric blends.
- [x] 5. Compare matched inputs, individual scores and independent previews from the inspector.
- [x] 6. Verify replay, engine isolation, regressions and native REAPER operation.

### Whole-exercise follow-up · 2026-12-28

See the [six-phase evidence and limits](docs/whole-exercise-verdict.md). These checks cover selected exercises from each chapter.

- [x] 1. Freeze ten scores and test correct and altered versions at named positions.
- [x] 2. Exercise separated breaks and crossings and alternating 5+5 subdivisions across C, D and F.
- [x] 3. Compare alternative reductions, nested figures and explicitly retained structural points.
- [x] 4. Verify common-chord pivots, applied dominants and sustained harmony.
- [x] 5. Combine a ground, voice exchanges of a figure and suspensions in six statements. Listen to complete settings.
- [x] 6. Run the full suite, challenge edits, fixed matrix replay, native REAPER acceptance and external score checks.
- [ ] Obtain independently adjudicated whole scores and test contextual exceptions beyond the frozen examples. Check in-app engraved spellings when supported. Investigate the stalled combined workbench run.

### ReaFux migration

The [1989 follow-up verdict](docs/edition-verdict.md) covers six phases in order.

- [x] Check 25 independently specified local musical decisions.
- [x] Extend paired and imitative writing and measure all 180 fixed-reference combinations.
- [x] Infer successive reductions from three sounding lines and report perfect parallels.
- [x] Plan phrase-level key changes and check a 30-note chorale.
- [x] Combine historical techniques across four spans in three optional designs.
- [x] Compare randomized seeds by ear and publish a scoped verdict.
- [x] [Classify all 105 Chapter 9 failures](docs/chapter-9-feasibility.md). Recover four cases, verify 101 empty fixed-input solution sets and preserve the 75 original takes.
- [x] [Reassess the 101 fixed-input failures](docs/chapter-9-options.md). Verify alternatives for 71, including 30 that retain the cantus. Keep joint planning, width and rhythm changes opt-in.
- [x] [Verify Phrygian cadences](docs/chapter-9-options.md#5-phrygian-cadences) against the 1989 edition. Cover all 30 remaining placements through an opt-in paired cadence with unchanged defaults.
- [x] [Audition the 30 Phrygian placements](docs/phrygian-listening.md) with distinct voices in REAPER and compare all 15 verified range alternatives.

Follow the [six-phase textbook parity plan](docs/textbook-parity-plan.md) in order. Keep species knowledge in the ruleset package. The core generation engine must run with that package absent.

- [x] 1. Remove the counterpoint domain default and verify package isolation.
- [x] 2. Reconcile the twelve local specification sections with the rule and policy inventories.
- [x] 3. Build hand-annotated cases and independent bounded reference checks.
- [x] 4. Resolve the reproduced musical discrepancies inside the ruleset package.
- [x] 5. Verify bounded solution sets and diagnose the fixed-reference failures.
- [x] 6. Run held-out and native REAPER acceptance and publish the [scoped verdict](docs/textbook-verdict.md).
- [x] Resolve the nine default-range planning limits. Four now produce valid studies and five have independently verified empty cadence domains.
- [x] Verify [minimum expansions for the five range-limited cases](docs/textbook-verdict.md#minimum-range-adjustments) and offer suggestions without changing recipes.
- [x] Extend verified advice to 12 two-part placements and 36 three-part assignments and textures. Test both limits, split changes and inconclusive searches.
- [x] Identify the 1989 Morningside edition and [audit all ten chapters at the topic level](docs/salzer-schachter-1989.md). Reproduce differences from v1.
- [x] Add the opt-in [1989 exercise profile](docs/edition-1989.md), preserve v1 replay, test the five Chapter 9 pairings and reassess the five range cases. All 180 edition plans passed at default limits.
- [x] Advanced studies 1. Add multi-entry imitation and optional extended paired answers. Check transformations, saved replay and altered answers.
- [x] Advanced studies 2. Check structural motion and foreground prolongations independently. Extract a separate structural take.
- [x] Advanced studies 3. Add melody-led SATB phrase and cadence planning while retaining the chord-list generator. See the [tested workflows](docs/advanced-studies.md).
- [x] Cover the 20 Chapter 10 analyses with isolated historical voice-leading exercises, graph replay and musical checks.
- [x] [Review REAPER previews by ear](docs/chapter-10-listening.md) for the chapter, advanced studies, fourth and florid species and five range cases. Revisit the two earlier solo and ensemble comparisons.
- [ ] Review longer settings and additional dissonance treatments against independently annotated scores.
- [x] [Repeat the REAPER listening review with distinct instruments](docs/ensemble-review.md) and assess inner voices against isolated parts.
- [x] Compare tenor colors and register-dependent dynamics in a separate playback mix. Replay all 31 studies without changing musical events.

- [x] Run native REAPER acceptance, preserve input fixtures, compare first-species policies and verify fourth-species feasibility independently.
- [x] Add intentional two-bar holds, supported suspension patterns, compatible cantus planning, modal inflections, three-voice positions and sonority checks.
- [x] Validate all 36 planned three-part combinations, named ornaments, mixed florid rhythms and key-aware spelling in generation and evaluation.
- [ ] Cross-check the three-part results against independently annotated exercises and extend the notation bridge when per-note spelling is available. See [acceptance and outstanding coverage](docs/textbook-acceptance.md).

- [x] 1. Inventory canonical obligations, policy presets, source files and tests.
- [x] 2. Implement deterministic bounded search and cantus generation/evaluation.
- [x] 3. Generate and evaluate first species above and below a reference.
- [x] 4. Integrate persistent generator cards, rule settings, comparison and saved takes.
- [x] 5. Verify the shared engine with chromatic twelve-tone rows.
- [x] 6. Expand to species 2–5, three against one, combined textures and SATB triads.
- [x] Check native generator playback and listen to rendered duets and SATB. Live linked MIDI remains a separate acceptance task.

Direct audition now supports one-shot and looping playback of node outputs using SWS preview and a built-in synth. Native checks covered silent preview timing, looping, stopping, cleanup and project isolation. Listening checks with real instruments and project-linked MIDI are still pending.

The graph now switches between ScoreWright notation and piano roll previews, sharing positions, selection and zoom. Both directions have been verified in REAPER.

ScoreWright SDK v1 now engraves read-only staff previews inside graph cards. Native Phrases and nested Composition views were checked in REAPER. Further notation work could add project-aware meter, key signatures and navigation through longer excerpts.

Graph workspaces now share named definitions and linked or pinned references. Custom tabs, independent copies, pitch/rhythm composition and optional dynamics are implemented. The next native acceptance check is interactive review of workspace navigation, card layout and real MIDI routing.

The Composition title bar automatically tracks runtime Lua changes at launch. The regular workbench and offline previews share the revision stored in REAPER for this checkout.

The primary GUI now follows the user's selected **B — Calm musical cards** mockup: searchable node library, spacious central graph, contextual inspector, and nested phrase/section views with breadcrumbs. The intended workflow is REAPER capture, development and assembly in ReaForm, then detailed manual editing in REAPER. Reusable material and transformations come first; rulesets remain critical. Piano-roll/notation panels are deferred. The earlier palette/canvas implementation described below remains available as secondary tooling.

Under that interface, ReaForm retains its generic Lua/ruleset foundation and isolated, versioned composition workflow over a general DAG. The earlier Composition Utility-inspired palette cards, simultaneous voice rows, clip variations, section flow, and Mermaid-style map remain available. Musical purpose, authored overlays, history, MIDI transactions, persistence/recovery, and scratch-action infrastructure are preserved. The new workbench's rendering, nested navigation, selection, and offline setting propagation were checked in REAPER 7.86+dev1202; real MIDI/action/playback acceptance remains pending.

Main modules and responsibilities:

- `main.lua`: top-level entry surface for shared loading, orchestration helpers, and services
- `reaform/core/`: shared object/ruleset contracts, canonical schema normalization, IDs, and in-memory registries
- `reaform/contracts/`: formal evaluation context and evaluation result contracts
- `reaform/engine/`: generic generation/evaluation flow and small dispatch/classification helpers
- `reaform/rulesets/`: placeholder domain rulesets with directory-level wrapper entry points for counterpoint, serialism, neo-Riemannian work, Schenkerian reduction, and custom extension
- `reaform/tests/`: contract, behavior, and foundation-level architectural coverage

Current working features:

- generic object, constraint, transformation, and ruleset validation
- top-level ruleset loading and orchestration through `main.lua`
- workflow/controller actions for interactive use above `main.lua`
- shared generation and evaluation entry points across multiple rulesets
- canonical normalization for legacy object/ruleset inputs
- in-memory registries for objects, relationships, analyses, rulesets, and profiles
- formal evaluation context/result normalization
- four revisitable composition workspaces with automatic/manual/pinned graph connections
- immutable change sets, historical comparisons, branch/restore, action capture, and arbitrary authored overlays
- explicit MIDI ownership, debounced direct-edit capture, guarded writes, compensation, and restart journals
- offline acceptance walkthrough and simulated GUI/native API coverage

Obvious gaps:

- migration and richer orchestration behavior beyond the new JSON-safe persistence save/load/import helpers
- user-owned REAPER/ReaImGui/MIDI/action integration acceptance
- broader capture scope, event-mapping/conflict UI, musical orchestration, and revision storage scaling
- broader engine split from the lockfile
- ruleset packaging with profiles/rules/transforms/analyses subtrees
- deeper analysis-lens and transform semantics beyond the new registration seams
- default `lua` command availability on `PATH`

## Documentation Alignment Matrix

| Requirement / feature | Source | Current status | Implementation notes | Risk |
| --- | --- | --- | --- | --- |
| Ruleset-driven generic shared core | `README.md`, `docs/architecture.md`, lockfile core principle | Complete | Shared engine still delegates musical meaning to rulesets. | Low |
| Legacy `MusicalObject` contract remains stable | `docs/architecture.md`, existing tests | Complete | Kept public legacy shape and added canonical normalization behind it. | Low |
| Canonical object/profile/evaluation schemas | `docs/ReaForm_Lockfile.md` | Partial | Added normalization helpers, formal evaluation contracts, and stricter validation for several optional ruleset/profile fields, but not full schema enforcement for every future field. | Medium |
| Shared registries for objects/relationships/analyses/rulesets/profiles | `docs/ReaForm_Lockfile.md` | Partial | Added minimal in-memory registries with thin APIs plus transform and analysis-lens registration seams. | Medium |
| Formal evaluation context/result objects | `docs/ReaForm_Lockfile.md` | Partial | Added contracts and evaluator integration; generator/transform contracts remain smaller than target. | Medium |
| Schenkerian placeholder ruleset | `docs/ReaForm_Lockfile.md`, `docs/status-against-lockfile.md` | Complete | Added minimal placeholder using shared APIs only. | Low |
| Persistence boundary | `docs/ReaForm_Lockfile.md` | Partial | Added JSON-safe save/load helpers, project-state import into live registries, a top-level orchestration facade for reset/import/export flows, migration notes, and version-aware migration dispatch with `v1 -> v2` upgrades for project/ruleset payloads, but not broader future-version migration support yet. | Medium |
| Broader engine decomposition | `docs/ReaForm_Lockfile.md` | Partial | Added classifier/dispatcher/constraint evaluator plus a small top-level `main.lua` orchestration surface for common run flows. | Medium |
| Anti-counterpoint regression coverage | lockfile explicit anti-regression rules | Partial | Added static and runtime coverage for shared core/engine source and multi-ruleset tests. | Medium |
| Repository validation command works in local environment | `README.md`, `docs/testing-and-contributing.md` | Partial | Validation succeeds with a workspace-local Lua 5.4 runtime; the plain `lua` command still depends on `PATH`. | Medium |
| Host-independent top-level script loading | REAPER execution, `main.lua`, `reaform/tests/runner.lua` | Complete | Top-level scripts now resolve Lua modules relative to their own file location instead of the host process working directory. | Low |

## Development Phases

### Phase 0: Safety And Validation

- Status:
  - [x] Preserve current public entry points and legacy shapes.
  - [x] Expand architecture tests before deeper refactors.
  - [x] Record runtime validation blockers and exact command results.
  - [x] Unblock runtime Lua validation with a workspace-local interpreter.

### Phase 1: Core Model Alignment

- Status:
  - [x] Introduce canonical schema normalization for objects, rulesets, profiles, and evaluation payloads.
  - [x] Add in-memory registries for objects, relationships, analyses, rulesets, and profiles.
  - [x] Keep shared APIs thin and compatibility-oriented.
  - [x] Add minimal persistence-backed storage for project, ruleset, and profile state.

### Phase 2: Engine Contract Alignment

- Status:
  - [x] Continue decomposing evaluation/generation internals where immediately useful.
  - [x] Extend formal result classification and shared strategy dispatch.
  - [x] Add transform registration seams.
  - [x] Add analysis registration seams beyond the minimal record registry boundary.

### Phase 3: Persistence And Packaging

- Status:
  - [x] Add versioned persistence for project, ruleset, and profile state.
  - [x] Gradually expand ruleset packaging structure without cosmetic churn.
  - [x] Add serialization coverage.
  - [x] Add project-state restore/import helpers.
  - [x] Add migration notes.

### Phase 4: Validation And Polish

- Status:
  - [x] Improve test breadth with runtime persistence and registration coverage.
  - [ ] Reconcile remaining doc/code drift.
  - [x] Tighten acceptance coverage for registries, persistence, and multi-ruleset loading.

### Phase 5: Interactive Loop

- Status:
  - [x] Add a small workflow/controller layer above `main.lua`.
  - [x] Add a minimal REAPER GUI script for generate/evaluate/transform testing.
  - [x] Add session-state handling for the active ruleset and last results.

## Task Breakdown

### Task 0: AI Edit-Tracking Policy

- Goal: ensure all AI-driven repository edits keep planning and logging artifacts synchronized.
- Affected files: `.github/copilot-instructions.md`, `docs/testing-and-contributing.md`, `DEVELOPMENT_PLAN.md`, `DEVELOPMENT_LOG.md`
- Implementation steps:
  - [x] Add repository-level Copilot instruction requiring plan/log updates for every AI edit.
  - [x] Add contributor-facing rule in testing/contributing guidance.
  - [x] Record the policy rollout in the development log.
- Tests or validation: static review of policy text and cross-file consistency.
- Acceptance criteria: rule is documented in both AI instructions and contributor workflow docs.
- Dependencies: none.
- Rollback notes: remove policy sections if project governance changes.

### Task 1: Plan And Log Artifacts

- Goal: capture the repository audit, phase ordering, and validation history in-repo.
- Affected files: `DEVELOPMENT_PLAN.md`, `DEVELOPMENT_LOG.md`
- Implementation steps:
  - [x] Summarize current architecture.
  - [x] Build alignment matrix.
  - [x] Record command evidence and blockers.
- Tests or validation: static document review.
- Acceptance criteria: both files exist and reflect current code.
- Dependencies: repository audit.
- Rollback notes: none.

### Task 2: Compatibility-Oriented Canonical Schemas

- Goal: add richer internal normalization without breaking legacy public shapes.
- Affected files: `reaform/core/schemas.lua`, `reaform/core/musical_object.lua`, `reaform/core/ruleset.lua`, `reaform/core/ids.lua`
- Implementation steps:
  - [x] Normalize legacy objects into canonical structures.
  - [x] Normalize legacy rulesets into canonical structures.
  - [x] Preserve compatibility aliases.
  - [x] Add evaluation context/result normalization.
- Tests or validation: foundation tests for legacy normalization and formal evaluation payloads.
- Acceptance criteria: existing object/ruleset entry points still work and new normalization helpers exist.
- Dependencies: shared validation helpers.
- Rollback notes: remove new helpers and revert public modules if compatibility regresses.

### Task 3: Minimal Shared Registries

- Goal: provide lockfile-aligned seams for stored shared state.
- Affected files: `reaform/core/object_registry.lua`, `reaform/core/relationship_graph.lua`, `reaform/core/analysis_registry.lua`, `reaform/core/ruleset_registry.lua`, `reaform/core/profile_registry.lua`
- Implementation steps:
  - [x] Add in-memory object registry APIs.
  - [x] Add relationship registry APIs.
  - [x] Add analysis registry APIs.
  - [x] Add ruleset registry APIs.
  - [x] Add profile registry APIs.
- Tests or validation: foundation tests covering create/query/update flows.
- Acceptance criteria: thin registry APIs exist and round-trip their stored values in memory.
- Dependencies: canonical schemas.
- Rollback notes: safe to remove if a different registry boundary is chosen later because no persistence is introduced yet.

### Task 4: Formal Evaluation Seams

- Goal: move evaluator internals toward declared contracts without changing ruleset semantics.
- Affected files: `reaform/contracts/evaluation_context.lua`, `reaform/contracts/evaluation_result.lua`, `reaform/engine/evaluator.lua`, `reaform/engine/evaluation_classifier.lua`, `reaform/engine/constraint_evaluator.lua`, `reaform/engine/strategy_dispatcher.lua`, `reaform/engine/generator.lua`
- Implementation steps:
  - [x] Formalize evaluation context creation.
  - [x] Formalize evaluation result creation.
  - [x] Add classifier helper.
  - [x] Add dispatcher helper.
  - [x] Keep current ruleset hooks intact.
- Tests or validation: behavior and foundation coverage for classification and Schenkerian execution.
- Acceptance criteria: evaluator returns normalized evaluation data while current rulesets still use the same shared APIs.
- Dependencies: canonical schemas.
- Rollback notes: revert evaluator/generator internals only; public API remains small.

### Task 5: Placeholder Completeness And Anti-Regression Tests

- Goal: complete missing placeholder coverage and lock in non-counterpoint assumptions.
- Affected files: `reaform/rulesets/schenkerian/basic_reduction.lua`, `reaform/tests/test_foundation.lua`, `reaform/tests/runner.lua`
- Implementation steps:
  - [x] Add Schenkerian placeholder.
  - [x] Add registry and contract tests.
  - [x] Add static shared-layer anti-regression checks.
  - [x] Execute the repository test runner with a Lua runtime.
- Tests or validation: repository test runner with a workspace-local Lua 5.4 runtime.
- Acceptance criteria: new ruleset and suite are present and integrated into the runner.
- Dependencies: shared evaluator and generator.
- Rollback notes: low risk; placeholder and tests can be removed independently if they prove incompatible.

## Risk Register

- Undocumented behavior in current rulesets: canonical normalization may reveal assumptions that were previously implicit. Mitigation: keep compatibility aliases and avoid changing ruleset payloads directly.
- UI/host regressions: simulated API coverage cannot establish installed-extension, native window, editor-context, theme, or MIDI/undo parity. All live checks remain user-owned.
- Action scope: dedicated scratch state is journaled and compensated, but arbitrary scripts can affect globals, files, other projects, or deferred work beyond the declared MIDI boundary.
- Storage scaling/concurrency: full revision snapshots have no compaction; optimistic disk checks detect stale sessions but do not provide a cross-process file lock. Use one writer per document.
- Data migration risk: future persistence work will need an explicit migration story because the public legacy object shape and canonical shape now coexist. Mitigation: keep conversion seams explicit.
- Broken compatibility: evaluator/generator internals now normalize more data. Mitigation: preserve current entry points and rule hook signatures.
- Test gaps: runtime execution now works with a workspace-local interpreter, but the default `lua` command still depends on local environment setup. Mitigation: keep the documented fallback command and consider checked-in tooling policy later.
- Documentation conflict: some docs describe the pre-registry skeleton while the lockfile describes a larger target. Mitigation: update current-state docs only where code now changed and keep future-facing language explicit.

## Immediate Next Actions

- [x] Treat the workspace-local Lua runtime as an ignored local convenience rather than a committed repository dependency.
- [x] Introduce a small `main.lua` shared entry surface.
- [x] Start the ruleset packaging transition with directory-level `ruleset.lua` wrappers.
- [x] Tighten ruleset/profile schema validation beyond normalization defaults.
- [x] Give persisted-only imported rulesets/transforms a formal non-executable state/API.
- [x] Expand `main.lua` from a thin loader into a small orchestration facade for common repository flows.
- [x] Add migration notes.
- [x] Implement version-aware persistence migration dispatch and rejection rules.
- [x] Add the first real stepwise migration path for persisted project/ruleset state.
- [x] Build a tiny workflow/controller layer above `main.lua` for GUI-safe actions.
- [x] Build a minimal REAPER GUI script on top of that workflow layer.
- [x] Add session-state handling for the GUI loop.
- [x] Refine the REAPER GUI output and interaction behavior after firsthand testing.
- [ ] Complete the ReaImGui migration and verify the new renderer in REAPER.
- [x] Add non-REAPER smoke-test coverage for the ReaImGui renderer, presenter, and theme adapter.
- [x] Implement the first composition pipeline with stackedit_reaimgui graph presentation, stage configuration/execution, history, invalidation, and persistence.
- [ ] User validates `reaper/pipeline_main.lua` inside REAPER using the pipeline checklist.
- [x] Implement the four-phase responsive composition foundation and workbench; retain the earlier prototypes.
- [ ] User validates `reaper/composition_main.lua` and native MIDI/action behavior using the responsive composition checklist.
- [ ] Resume additional persistence/profile migration work after the interactive loop exists.

## ReaImGui Migration Plan

### Phase 1 — Foundation modules (complete)
- [x] `reaper/color_utils.lua` — pure RGBA math, COLORREF conversion, WCAG contrast ratio.
- [x] `reaper/theme_adapter.lua` — REAPER theme sampling, semantic token table, change detection.
- [x] `reaper/imgui_style.lua` — token-to-ImGui PushStyleColor / PushStyleVar mapping.
- [x] `reaper/gui_presenter.lua` — view-model above the workflow, output formatting, action dispatch.
- [x] `reaper/gui_imgui.lua` — ReaImGui renderer, frame loop, startup + context management.

### Phase 2 — Validation and refinement (automated checks complete; manual checks pending)
- [x] Add numeric child flags and pin the ReaImGui 0.9 binding for API compatibility.
- [x] Balance window/child scopes when Begin/BeginChild returns false; release the context reference on close.
- [x] Add non-REAPER smoke coverage for renderer scopes, style balance, responsive layout, disabled actions, presenter workflows, and theme refresh.
- [x] Clear implicit session inputs and evaluations when changing rulesets, preserving registered objects and same-ruleset session results.
- [x] Run all four Lua suites: 53 tests passed, including 14 GUI tests (2026-11-25).
- [ ] Manual REAPER-hosted smoke test: open/render/close (user-owned).
- [ ] Manual theme-change smoke test: switch theme, verify palette updates (user-owned).
- [ ] Workflow parity check inside REAPER: ruleset select, generate, evaluate, apply transform where available (user-owned).
- [ ] Layout check inside REAPER at small and large window sizes (user-owned).
- [ ] Retire or wrap `reaper/gui_main.lua` once parity is confirmed.

Validation notes: the initial REAPER run reproduced a `BeginChild` boolean-versus-number startup error. Compatibility fixes have automated regression coverage, but the updated renderer has not been retested inside REAPER. Manual checks are left to the user by request; follow the checklist in `docs/testing-and-contributing.md`. Keep the original GUI until parity is confirmed.

### Phase 3 — Output improvements
- [ ] Upgrade the output panel from flat text lines to collapsible tree nodes.
- [ ] Add a status bar or header line showing active ruleset and last action result.
- [ ] Consider tab-based layout for rulesets once the transform panel has more content.

## Composition Pipeline — First Slice

The composition direction is now a pipeline whose stages operate on explicit musical objects. The first implementation deliberately fixes the topology to Generate → Transform → Evaluate. ReaForm owns musical state and execution; stackedit_reaimgui owns diagram presentation and native hit targets.

- [x] Add a versioned, JSON-safe pipeline definition with stable stage/edge IDs and per-stage ruleset/settings references.
- [x] Execute through shared `main.lua` services with explicit input references and type compatibility checks.
- [x] Preserve distinct material objects, transform lineage, evaluation target references, and inspectable per-stage run history.
- [x] Invalidate changed stages and dependent results; block execution against stale inputs and retain previous outputs.
- [x] Persist pipeline metadata alongside existing project registries; reload settings/history with saved outputs marked stale.
- [x] Add `reaper/pipeline_main.lua` with clickable graph stages, ruleset/transform selectors, JSON parameters, individual/all-stage execution, history inspection, and save/load.
- [x] Resolve a configurable sibling stackedit_reaimgui checkout through its public positional flowchart API.
- [x] Use the 0.10 binding for the pipeline/library integration while keeping the original action GUI's 0.9 binding.
- [x] Pass 67 default tests and 68 opt-in checks against the real library with a simulated host; verify the opt-in suite from a foreign working directory.
- [ ] User performs REAPER startup/lifecycle, graph interaction, workflow, history, save/load, theme, and layout checks in `docs/testing-and-contributing.md`.
- [ ] Confirm host parity before replacing any existing GUI entry point.

Constraints of this earlier prototype: its graph has three fixed stages and uses shared registries. The separate responsive composition implementation below adds general topology, branches, MIDI write contracts, scheduling, and per-document state. Profile editing and dependency distribution/version pinning remain pending. No REAPER UI automation was performed for this slice, per user request.

## Responsive Composition — Versioned Action Foundation (implemented; host acceptance pending)

Accepted direction: Materials → Development → Arrangement/Form → Orchestration guides the user. Musical edits may be performed in REAPER through referenced native/custom/script actions or directly on linked MIDI. Relationships propagate source timing changes automatically. Manual and derived changes belong to durable revision history, with inspect/compare/restore/branch, explicit writable bindings, before-write captures, and conflicts when identity or scope cannot be reconciled. No REAPER launch, control, or host testing is authorized for this work session.

- [x] Add immutable composition revisions, branches, comparisons, restoration as a new revision, and optimistic commit guards.
- [x] Add a validated relational DAG and four-phase composition model with stable event/material identities and bounded expansions.
- [x] Add action descriptors and an isolated execution/capture contract; arbitrary action results remain versioned data.
- [x] Add reactive transactions, affected-branch propagation, explicit/manual/pinned links, conflicts, stale-work rejection, and scoped write recovery.
- [x] Add MIDI binding observation, pre-write capture, scope ownership, self-write suppression, and lossless MIDI event snapshots.
- [x] Add simulated host/action coverage for successful and interrupted propagation; preserve all earlier suites.
- [x] Add durable document persistence, write-ahead journals, replacement-gap backup recovery, and stale-file conflict detection.
- [x] Add an explicitly configured scratch-project provider with persistent ownership, deferred completion/cancellation, cached results, and restart recovery.
- [x] Add cooperative request coalescing and supersession; keep native blocking actions synchronous.
- [x] Add the four-phase guide, full branching connections graph, stage configuration, inspect/compare/restore/branch, MIDI links, and recovery surface using stackedit_reaimgui.
- [x] Add an offline walkthrough demonstrating independent edits, propagation, failed-write compensation, restore/branch/reload, and a reviewable document.
- [x] Update architecture, setup, limitations, and user-owned REAPER acceptance checklists.
- [ ] User performs all REAPER integration testing later.

Validation: 180 default tests across 11 suites; 182 with the actual stackedit library and a simulated host. A subsequent user-requested screenshot session verified startup and the Gather/Connections views in REAPER; native MIDI/action/playback acceptance remains pending. See DEVELOPMENT_LOG.md for command results and scope.

### Revisitable composition workspaces (implemented; live acceptance pending)

- [x] Replace the directional phase guide with direct Gather / Develop / Arrange / Orchestrate navigation; retain existing persisted phase IDs.
- [x] Add optional musical scale, formal role, stage intent, composition brief, review decisions, and listening notes independently of workspace.
- [x] Commit annotation/brief/review revisions without musical recomputation or MIDI publication; flag changed/unresolved realizations for review.
- [x] Create empty sketches, sketch notes, edit source data, copy independent material, and capture selected MIDI in any workspace; choose stage inputs across workspaces.
- [x] Limit graph-edit recomputation to changed topology and its dependents, preserving independent exploration.
- [x] Add sequence order, omission, per-input silence, ending silence, and typed realization/range controls; retain manual/pinned policies.
- [x] Show musical scale/role and dependency semantics in the shared composition map; preserve selection when moving a stage.
- [x] Add queued listening through verified existing MIDI links with project-specific transport and shared review prompts/history.
- [x] Pass 181 checks across 12 suites, including real stackedit integration with simulated APIs.
- [x] Capture actual Gather and Connections screenshots in REAPER; fix signed native theme color handling and shared text/surface contrast, with a regression test (182 checks total).
- [x] Support an optional initial window position for a fully visible offline screenshot preview.
- [ ] Complete user-owned REAPER layout, capture, playback, review, and persistence acceptance in the updated checklist.

### Reference-style palette and canvas GUI (implemented 2026-12-04)

- [x] Center the GUI on named material palettes and musical canvases rather than stage-configuration forms.
- [x] Add drag/drop, ordered duration-width clips, simultaneous named voice rows, and independent variations for repeated material.
- [x] Add chromatic transposition, retrograde, absolute-pitch inversion, time scaling/repeats, trimming, and rests; preserve raw MIDI messages/flags and same-tick source ordering.
- [x] Reuse whole canvases as palette material and arrange section-category canvases into an independently varied piece flow.
- [x] Share selection between canvas, musical hierarchy map, detailed recipe map, and existing inspector.
- [x] Keep layout in optional sketchbook metadata; preserve legacy documents, immutable history/branches, and historical pinned references.
- [x] Supply a pure, privately realized two-voice/three-section-placement example; retain saved-document precedence and explicit native links.
- [x] Pass 200 checks across 13 suites, including 18 canvas tests and real diagram-library integration with simulated native calls.
- [x] Visually inspect actual REAPER palette/canvas, clip inspector, section flow, and map; save unedited window screenshots.
- [x] Update README, architecture, operation, acceptance guidance, and development log.
- [ ] Complete broader real MIDI/capture/action/playback acceptance and lifecycle/theme checks.
- [ ] Consider reference utility's scale-relative/harmonic transformations, ties, and cycle operations after this interaction model is reviewed.

### Persistent transformation settings (implemented 2026-12-05)

- [x] Make each placement's stored recipe explicit in the inspector, including source and setting summary.
- [x] Default to automatic queued settings updates; batch edits per frame, keep idle frames inert, and retain manual Apply/Revert.
- [x] Add persistent bypass and settings-only reset while retaining independent placements, source references, and constraints.
- [x] Show settings and bypass state in the shared diagrams and open explicit row MIDI links from the clip panel.
- [x] Verify source-based regeneration without cumulative edits, linked MIDI bytes/lengths, reload/history, write compensation/retry, and no implicit bindings.
- [x] Pass 208 checks across 13 suites, including 26 canvas tests; update operation/architecture/acceptance guidance.
- [ ] Complete live visual/MIDI acceptance for the added controls; previous screenshots show the December 4 layout.

### Remaining development priorities

- [ ] User records native startup, lifecycle, diagram/editor interaction, MIDI fidelity, action context, undo, and restart acceptance results before replacing older entry scripts.
- [ ] Add a granular conflict/event-identity mapping inspector and refine numeric sequence ordering controls from acceptance feedback.
- [ ] Design audio/envelope/FX/routing capture adapters and explicit scope/restore contracts before enabling broader action scopes.
- [ ] Profile large MIDI/history workloads; plan snapshot deduplication, compaction, document migrations, and stronger file locking.
- [ ] Add musical orchestration strategies and optional bridges to existing Generate/Transform/Evaluate ruleset operations.
- [ ] Pin/package the stackedit/ReaImGui dependency versions for distribution.

## Assumptions And Defaults

- The lockfile remains the target architecture, but the repository should reach it incrementally and without large rewrites.
- Legacy public shapes remain supported until explicit migration work is planned.
- In-memory registries are the correct first step before persistence.
- GUI and pipeline orchestration remain thin layers above the shared engine; advanced musical behavior and the broader module layer remain future work.
- Validation now works through a workspace-local Lua 5.4 runtime even when `lua` is not on `PATH`.
