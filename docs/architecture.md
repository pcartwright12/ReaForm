# Architecture

## Overview

ReaForm combines a generic ruleset foundation with a versioned, responsive composition workbench. The newer composition workflow isolates each document, while the earlier ruleset and fixed-pipeline APIs retain their shared registries. The larger lockfile architecture remains a target.

The codebase is organized around these areas:

- `main.lua`: top-level entry surface for loading rulesets, exposing shared services, and orchestrating common repository flows
- `reaform/core/`: contract validation, canonical schema normalization, and in-memory registries
- `reaform/contracts/`: formal evaluation context and evaluation result contracts
- `reaform/engine/`: shared entry points plus small evaluation dispatch helpers
- `reaform/rulesets/`: domain-specific example rulesets with directory-level `ruleset.lua` wrappers
- `reaform/workflows/`: GUI-safe workflow/controller modules above `main.lua`
- `reaform/hosts/`: deterministic offline composition host
- `reaper/`: REAPER-hosted GUI entry scripts
- `reaform/tests/`: contract and behavior coverage
- `reaform/utils/`: validation and result helpers used across the repository

## Core Contracts

### `MusicalObject`

Defined in `reaform/core/musical_object.lua`.

Current required fields:

- `id`
- `type`
- `properties`
- `relationships`

Current public interface:

- `MusicalObject.validate(candidate)`
- `MusicalObject.create(payload)`
- `MusicalObject.normalize(payload)`

This remains intentionally generic, but the repository now includes a canonical normalization layer that can map the legacy object shape onto a richer internal structure with provenance, timestamps, ruleset scope, parent and child links, and version metadata. The public legacy shape remains supported for compatibility.

### `Constraint`

Defined in `reaform/core/constraint.lua`.

Current required fields:

- `id`
- `description`
- `applicable_object_types`
- `evaluation_function`

Current public interface:

- `Constraint.validate(candidate)`
- `Constraint.evaluate(constraint, context)`

`Constraint.evaluate` validates the contract, invokes the ruleset-supplied evaluation function with `pcall`, and normalizes the result into a `Result` object containing `passed` and `metadata`.

### `Transformation`

Defined in `reaform/core/transformation.lua`.

Current required fields:

- `id`
- `input_types`
- `output_types`
- `transform_function`

Current public interface:

- `Transformation.validate(candidate)`
- `Transformation.apply(transformation, input, context)`

The shared core does not decide whether a transformation is musically valid. It only validates the contract and executes the supplied transform function.

### `RuleSet`

Defined in `reaform/core/ruleset.lua`.

Current required fields:

- `id`
- `name`
- `domain`
- `object_types`
- `constraints`
- `transformations`
- `generator_strategy`
- `evaluation_strategy`

Current public interface:

- `RuleSet.validate(candidate)`
- `RuleSet.normalize(candidate)`

`RuleSet.validate` also validates nested constraints and transformations. Unknown fields are allowed and preserved with warnings, which leaves room for future growth without forcing the current engine to know every future ruleset capability.

The repository also includes in-memory registries for:

- objects
- relationships
- analyses
- rulesets
- profiles
 - transforms

These are intentionally minimal and now work alongside JSON-safe persistence save/load/import helpers plus the top-level `main.lua` loading surface.

## Shared Engine Flow

### Generation

Defined in `reaform/engine/generator.lua`.

Current public interface:

- `Generator.generate(ruleset, context)`

Flow:

1. Normalize the supplied ruleset.
2. Invoke the ruleset's `generator_strategy` through a shared strategy dispatcher.
3. Return a shared `Result` wrapper containing `ruleset_id` and the generated payload.

The engine does not interpret musical semantics itself. It delegates candidate meaning to the ruleset strategy.

### Evaluation

Defined in `reaform/engine/evaluator.lua`.

Current public interface:

- `Evaluator.evaluate(ruleset, context)`

Flow:

1. Normalize the supplied ruleset.
2. Create a formal `EvaluationContext`.
3. Evaluate each ruleset constraint through a dedicated shared constraint evaluator path.
4. Invoke the ruleset's `evaluation_strategy` with the original context, formal context, and normalized constraint outcomes.
5. Normalize the output into a formal `EvaluationResult`.

This is the current proof that rulesets share engine services while still defining their own domain behavior.

## Utilities

### `Validation`

Defined in `reaform/utils/validation.lua`.

Provides:

- warning and error record constructors
- table and array checks
- deep-copy helper for plain tables

### `Result`

Defined in `reaform/utils/result.lua`.

Provides:

- `Result.ok(data, warnings)`
- `Result.fail(errors, warnings, data)`
- `Result.merge_warnings(...)`

These helpers give the current repository a consistent success and failure shape across core and engine modules.

## Top-Level Entry Surface

`main.lua` now exposes a small repository app facade:

- `ReaForm.load_ruleset(name_or_module_path)`
- `ReaForm.register_ruleset(name_or_module_path)`
- `ReaForm.register_builtin_rulesets()`
- `ReaForm.get_ruleset_module_map()`
- `ReaForm.resolve_ruleset(candidate)`
- `ReaForm.resolve_transform(candidate)`
- `ReaForm.reset_state()`
- `ReaForm.import_project(project_or_path, options)`
- `ReaForm.export_project(metadata)`
- `ReaForm.generate(ruleset_reference, context)`
- `ReaForm.evaluate(ruleset_reference, context)`
- `ReaForm.apply_transform(transform_reference, input, context)`
- `ReaForm.create_composition(options)`
- `ReaForm.load_composition(path, options)`
- `ReaForm.registries`
- `ReaForm.persistence`
- `ReaForm.generator`
- `ReaForm.evaluator`

This is not the full lockfile `main.lua` yet, but it now acts as a small orchestration boundary rather than only a loader: callers can resolve rulesets and transforms, bootstrap built-in rulesets, reset registry state, import/export snapshots, and run shared generate/evaluate/transform flows from one surface.

## Rulesets

The repository currently includes these example rulesets:

- `counterpoint/ruleset.lua`
- `serialism/ruleset.lua`
- `neo_riemannian/ruleset.lua`
- `schenkerian/ruleset.lua`
- `custom/ruleset.lua`

Each wrapper currently delegates to one placeholder implementation file in its directory. They are placeholders, not full implementations of those domains. Their main architectural purpose is to prove that the same shared engine can host multiple musical systems without hardcoding one of them into the core while moving the repository toward a directory-based packaging model.

## Architectural Boundaries

The current repository already reinforces several important boundaries:

- Shared engine code does not define counterpoint-specific required concepts.
- Rulesets carry domain-specific types and behavior.
- Contract validation lives in shared modules, not inside individual rulesets.
- Tests check that non-counterpoint rulesets operate through the same generic entry points.

## Next Interactive Boundary

The next practical architectural step was a thin workflow/controller layer above `main.lua`, followed by a minimal REAPER GUI script.

That boundary should:

- translate GUI actions into stable workflow calls
- own active session state such as the selected ruleset and last results
- keep REAPER UI code separate from shared ruleset and registry logic

Planned first-class workflow actions:

- list rulesets
- select active ruleset
- generate
- evaluate
- apply transform
- list current objects/results

That workflow/controller layer now exists in `reaform/workflows/session_workflow.lua` and owns:

- active ruleset selection
- last generated object
- last evaluation
- last error
- available transforms for the active ruleset

That REAPER-hosted GUI script now exists in `reaper/gui_main.lua`. It consumes the workflow/controller layer and provides a first-screen loop for:

- ruleset selection
- generate
- evaluate
- transform selection/application
- output inspection

The next interactive architectural step is now to refine output presentation and session-driven UI behavior on top of that first loop.

The detailed plan for that interactive loop lives in [Interactive Loop Plan](interactive-loop-plan.md).

## Composition Pipeline

The earlier interactive slice remains available as a separate fixed Generate → Transform → Evaluate workflow:

- `reaform/core/pipeline.lua` owns the JSON-safe, version-1 pipeline schema, three ordered stages, stable graph IDs, and two explicit edges.
- `reaform/workflows/pipeline_workflow.lua` owns stage configuration, execution, invalidation, history, inspection, and save/load. Each stage specifies its own ruleset and named context parameters; Transform also specifies a transform ID.
- `reaper/pipeline_graph.lua` maps snapshots to `mermaid_reaimgui` positional flowchart calls and returns clicked stage IDs. It does not execute musical operations or own composition state.
- `reaper/pipeline_main.lua` hosts the graph and selected-stage inspector using ReaImGui 0.10. `reaper/imgui_api.lua` provides versioned binding loading; the original action GUI retains its 0.9 binding.

Execution follows the fixed edges, resolves explicit upstream object IDs, checks ruleset/transform object types, and delegates operations to `main.lua`. It uses no session-global "last object" as input. Every material-producing run creates a new canonical registered object with pipeline/stage/run provenance. Transform output records its parent and a `transforms_from` relationship; evaluation is stored in the analysis registry against the actual transformed object.

Configuration changes invalidate the affected stage and its downstream stages. Rerunning an upstream stage invalidates dependent results even when the musical payload is identical, because the output has a new identity. Failed runs prevent downstream reuse; prior output references and run history remain inspectable. A successful evaluation stage means evaluation executed successfully; its musical classification can still report failure.

Pipeline snapshots live in project `metadata.pipeline`, with their own schema version. The existing project persistence format stores registry objects, analyses, relationships, executable ruleset module references, and pipeline history together. Loading first validates the pipeline definition, then restores registries and marks saved results stale against the current code. This remains a shared-registry workflow, not an isolated multi-document session.

The dependency is loaded from a configurable local `stackedit_reaimgui` checkout. Native flowcharts inherit the host's ImGui style. Automated checks use a simulated host, including opt-in checks against the actual dependency; real REAPER interaction and rendering remain user-owned validation. That older workflow keeps its fixed topology and registry persistence format.

## Responsive Composition Boundary

The primary GUI now follows concept B. `reaform/workflows/graph_workbench.lua` projects a selected phrase/section's canonical upstream subgraph, stops at nested group boundaries, includes scoped loose nodes, and lays out stable layers with upstream ordering to avoid unnecessary crossings. It does not own musical data or execute material. `reaper/composition_workbench.lua` draws native flat cards, separate input/output ports, wires, overview, breadcrumbs, library, and contextual settings. Selection/pan/zoom/drag are view operations; authored settings and port connections queue existing presenter commands after ImGui scopes close. The optional node `graph_scope` is validated independently of the acyclic musical edges, including owner existence and nesting-cycle checks. Parallel connections append inputs instead of replacing the previous voice. New library operations reuse existing relation/action/sequence/parallel semantics; no generation or evaluation capability is implied by placeholder rulesets. Previous palette, arrangement, and detailed tools remain accessible.

The newer workflow represents freely revisitable composition activities over a general DAG. `composition_workspace.lua` defines activity labels, musical-scale choices, review states, and listening prompts; persisted phase IDs remain unchanged. `composition_graph.lua` validates node/edge identities, cycles, input counts, optional musical context, canvas roles, sequence placement, and automatic/manual/pinned links. Source, action, relation, sequence, and parallel nodes operate on explicit beat-based materials. `relational_engine.lua` evaluates affected branches, omits disabled sequence inputs, includes authored silence, tracks stale/manual paths, merges authored overlays, and retains previous valid results on conflicts.

`composition_canvas.lua` projects that DAG as palettes, canvas tabs, simultaneous voice rows, and an ordered piece flow. Optional `sketchbook` metadata stores names, membership, and category; it does not duplicate material. Every placement is a unique relation node, allowing repeated references and independent variations. Row/flow sequences concatenate clips; parallel canvas nodes combine voices at time zero and use the longest voice duration. `material.lua` implements bounded parallel merging and clip variations (chromatic transpose, absolute-pitch inversion, paired-note retrograde, trim, time scale, repetition, and rests). Legacy sequence documents project without mutation; adding a voice introduces a parallel parent while pinned historical edges keep their original source. Canvas plans validate graph and layout together, then use existing transactions/history/persistence.

`transformation_settings.lua` projects missing defaults for UI comparison, summarizes saved recipes, and resets only transformation fields. Relation `operation` values remain the canonical persistent settings; optional boolean `bypass` skips those transformations without discarding their values. Material realization always starts from an input snapshot, so edits do not compound on a previous output. The clip panel defaults to automatic queued updates, batches that frame's edited settings, and leaves idle frames inert. Manual staging/revert/apply remains available. Draft controls synchronize when recipe/selection/history changes, and output publication uses the existing guarded writes and compensation. The maps share setting summaries; MIDI-link navigation selects the row without creating a binding. New bypass metadata is optional in version-1 documents.

`revision_store.lua` privately stores immutable full states and supports prepare/commit tokens, branch heads, compare, and restore-as-new-revision. `composition_workflow.lua` owns document state, source guards, binding observation, action receipts, failed attempts, and recovery. It does not use or replace the legacy object registries. `document_file.lua` verifies JSON/checksums and replaces files with backup recovery; workflow autosave checks for a changed disk document and journals writes before publication.

Actions are persistent references to native/custom/script REAPER commands, not app-owned editing tools. `action_reference.lua` resolves and fingerprints an implementation, establishes selection, executes a copy through an injected host, validates capture scope, and reconciles event identities. Arbitrary authored changes are three-way overlays. Action snapshots are authoritative for restoration; recipes govern recomputation, which can differ for nondeterministic actions.

`midi_snapshot.lua` roundtrips complete raw MIDI event bytes, flags, and unknown messages. `midi_binding.lua` separates ownership of contents, duration, position, and track assignment. `write_transaction.lua` captures/checks all targets, applies and verifies writes under one undo group, finalizes persistence, and compensates partial failures. Recovery blocks publication until resolved. `composition_scheduler.lua` coalesces queued edits and rejects obsolete prepared work; observation is opt-in and debounced.

`reaper/midi_host.lua` is an inert injected adapter until explicit methods are invoked. It resolves project/item/take identities and refuses active-project fallbacks. `reaper/midi_workspace.lua` requires a dedicated user-configured scratch project distinct from all linked composition projects. It journals ownership/preimages/completed results, stages action input, validates dispatch context, supports deferred completion/cancellation/restart, and restores scratch state. This is a project-local isolation mechanism, not a sandbox for arbitrary script side effects.

`composition_presenter.lua` supplies palette/canvas catalogs, musical and detailed recipe maps, independent source creation, note sketching, musical context, realization-specific reviews, historical inspection, and branch/restore controls. Annotation/brief/layout changes commit revisions without musical recomputation; graph edits evaluate changed topology and its dependents, leaving independent branches untouched. `reaper/composition_canvas.lua` renders material cards, duration-width clips, shared selection, drag/drop, and variation inspectors. `reaper/composition_main.lua` retains advanced recipes/history/links/setup and queues callbacks outside active ImGui scopes. Its fresh example is built privately by `examples/palette_canvas.lua` with pure memory-host operations; saved documents take precedence. Shared listening uses verified existing MIDI bindings and project-specific transport APIs. Construction performs no native application calls. Automated rendering and host tests inject fake API tables. Palette, arrangement, and map visuals were checked in REAPER 7.86+dev1202; native MIDI/action/playback acceptance remains pending.

See [Responsive Composition](responsive-composition.md) for setup, operation, persistence guarantees, capture boundaries, and current limitations. Full semantic orchestration, audio/FX/automation support, revision compaction/merging, and stronger cross-process storage remain future work.

For the larger architecture that the project intends to reach, see [Status Against Lockfile](status-against-lockfile.md).
