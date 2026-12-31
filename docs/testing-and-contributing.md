# Testing and Contributing

## Running Tests

From the repository root:

```powershell
lua reaform/tests/runner.lua
```

The runner loads:

- `reaform.tests.test_musical` exercises seeded generation, evaluation, negative fixtures and cross-domain rule configuration. See [batch and sibling comparison commands](reafux-migration.md).

- `reaform.tests.test_contracts`
- `reaform.tests.test_behavior`
- `reaform.tests.test_foundation`
- `reaform.tests.test_gui`
- `reaform.tests.test_pipeline`
- `reaform.tests.test_responsive`
- `reaform.tests.test_reaper_adapter` (injected native-shaped API only)
- `reaform.tests.test_composition_durability`
- `reaform.tests.test_composition_scheduler`
- `reaform.tests.test_action_workspace` (injected native-shaped API only)
- `reaform.tests.test_composition_ui` (simulated renderer only)
- `reaform.tests.test_composition_canvas` (canvas operations, variations, legacy compatibility, and simulated renderer)
- `reaform.tests.test_graph_workbench` (nested views, node library, port connections, settings, history, and simulated gestures)

It prints one line per suite and exits non-zero if a suite crashes.

## What The Current Tests Cover

### Contract Coverage

`reaform/tests/test_contracts.lua` checks:

- `MusicalObject` creation and required field validation
- `RuleSet` validation failure on incomplete definitions
- warning behavior for unknown `RuleSet` fields
- stricter failure cases for malformed optional `RuleSet` and `Profile` schema fields
- `Constraint.evaluate`
- `Transformation.apply`

### Behavior Coverage

`reaform/tests/test_behavior.lua` checks:

- `main.lua` ruleset loading and directory-level wrapper exposure
- live ruleset execution-state reporting through the top-level surface
- top-level `main.lua` orchestration helpers for built-in bootstrap and ruleset/transform resolution
- serialism generation and evaluation through shared APIs
- neo-Riemannian transformation execution through shared APIs
- counterpoint generation and evaluation through shared APIs
- custom ruleset pluggability without engine modification

These tests are intentionally small, but they enforce the current architectural claim that the engine can host multiple domains without being rewritten around one of them.

### Foundation Coverage

`reaform/tests/test_foundation.lua` checks:

- legacy object normalization into the richer canonical schema
- in-memory object, relationship, analysis, ruleset, and profile registries
- transform registration and analysis-lens registration through saved rulesets
- JSON-safe persistence round-trips for project, ruleset, and profile state
- project-state import back into live registries, with executable ruleset restoration when `module_path` resolves
- version-aware project/ruleset migration dispatch, including `v1 -> v2` upgrades and rejection of unsupported future versions
- top-level `main.lua` import/export and reset-state orchestration
- workflow/controller actions for ruleset selection, generate/evaluate/transform flows, object listing, and session-state retention
- non-REAPER smoke coverage for the `reaper/gui_main.lua` interactive entry module
- top-level `main.lua` registration through the shared ruleset registry surface
- persisted-only ruleset/transform execution-state reporting and clear non-executable failures
- formal evaluation context and evaluation result contracts
- Schenkerian placeholder ruleset loading through the shared APIs
- anti-regression checks that shared core and engine files do not require counterpoint-specific concepts

### GUI Coverage

`reaform/tests/test_gui.lua` runs without REAPER and checks:

- presenter generation/evaluation across all five built-in rulesets, transforms where available, and errors for rulesets without transforms
- ruleset/transform cycling, independent view-model snapshots, error recovery, and bounded output formatting
- disabled evaluate/transform controls before generation and same-frame output updates
- clearing current material and evaluation after switching rulesets, retaining stored objects and results when reselecting the same ruleset
- fallback theme tokens, native color conversion, unchanged/changed theme refresh, and packed RGBA colors
- numeric child flags, collapsed/clipped window scopes, style-stack balance, closing-frame state, and wide/narrow layout selection using a simulated ReaImGui API

These tests validate Lua behavior and API call contracts, including numeric palette contrast checks and signed native theme colors. They do not confirm actual rendering, installed-extension compatibility, native window lifecycle, or visual theme acceptance. The current default suite has 220 tests across 13 suites, including 16 original GUI tests, 14 pipeline tests, 24 composition UI tests, 26 canvas tests, and 14 graph workbench tests.

### Pipeline Coverage

`reaform/tests/test_pipeline.lua` checks explicit material flow, registered provenance, output history, downstream invalidation, unchanged-setting behavior, type mismatch and hook errors, input readiness, JSON-safe settings, save/load, malformed-file rejection, diagram submissions, selection, and GUI frame/style-scope balance.

The opt-in integration uses the actual local `mermaid_reaimgui` package with simulated native calls. It verifies committed three-node/two-edge geometry, a node click, native-scope balance, Mermaid source export, the workspace view model, a branching connections graph, and both musical/detailed canvas maps. It does not control REAPER.

```powershell
.\.tools\lua-5.4.0\lua54.exe reaform/tests/runner.lua --stackedit
# Optional dependency path:
.\.tools\lua-5.4.0\lua54.exe reaform/tests/runner.lua --stackedit 'C:/path/to/stackedit_reaimgui'
```

Expected result: 222 tests across 14 suites. The default suite needs no `stackedit_reaimgui` checkout. Both runners resolve modules relative to their script paths and can execute from outside the repository.

## Responsive Composition Validation

The new suites cover immutable revisions and stale/tampered plans; DAG branches, manual/pinned edges, length propagation and fixed-boundary conflicts; arbitrary action references, changed implementations, interactive completion and event targeting; lossless raw MIDI, unknown messages, offsets and take properties; authored additions/deletions/nested changes and ambiguous identities; external edits, debounce and self-write suppression; scoped native-shaped writes, project/GUID lookup, undo/context restoration; partial-write rollback and failed recovery; disk failures, replacement-gap backup recovery, stale document sessions and interrupted commits; queue coalescing/supersession; scratch ownership, scope rejection, cancellation, completion caching and restart; and renderer queuing, scopes, phase/history/branch controls, and inert construction/rendering.

Fixtures are memory hosts and plain Lua API tables. No suite launches, attaches to, controls, or tests a running REAPER. The actual stackedit library is exercised headlessly only. The offline example provides another reviewable acceptance walkthrough:

```powershell
.\.tools\lua-5.4.0\lua54.exe examples/responsive_composition.lua
```

Workspace coverage additionally checks arbitrary workspace order, selection after moving a stage, musical-context validation and legacy loading, review persistence and changed-material flags, metadata changes without action execution or MIDI writes, independent source copies without unrelated recomputation, typed note sketching, source JSON validation, atomic selected-MIDI capture, ordered/omitted/repeated inputs with silence, omission of unresolved inputs, placement/range validation, and project-specific listening with stale-capture, active-transport, take-identity, recording, and competing-pass protections. Listen/stop callbacks remain queued; stop stays available in history and empty workspaces.

### User-owned responsive composition checklist

For the selected B design, start with `reaper/graph_preview.lua` to open a fresh, non-saving offline example. Check the searchable node library, source-relative settings, separate phrase input ports, card dragging, background panning, zoom, overview, group opening, and breadcrumbs. The normal entry restores saved documents and now opens the graph surface. MIDI links and host setup remain explicit. The earlier palette/canvas checks below apply to the secondary tools. Piano-roll and notation views are deferred.

Transformation-setting coverage includes one queued change per edited frame, no idle commits/writes, noncompounding source-relative edits, independent placements, exact simulated linked MIDI bytes and lengths, source propagation, persisted bypass, reset, manual staging/revert/apply, switching back to automatic, historical edit blocking, restored draft synchronization, invalid-result retention, compensated write failure and explicit retry, constraints preserved by reset, settings on maps, and explicit row-link navigation without host writes.

For live acceptance, link a voice output in a dedicated project and change transpose from +3 to +5 and duration ratio to 2. Verify source notes stay intact, that occurrence uses +5 from source, and linked MIDI contents/owned length update after the queued edit. Check bypass/unbypass, Reset, manual Apply/Revert, source recapture, undo/history/reload, and recovery. Confirm idle frames produce no musical changes. These added controls were not exercised in the December 4 screenshot session.

Read [setup and limitations](responsive-composition.md) first. Limited visual checks on 2026-12-04 in REAPER 7.86+dev1202 verified the palette/two-voice canvas, clip inspector, A–B–A section flow, and musical map. Raw screenshots are in `output/screenshots/reaform-{palette-canvas,section-flow,musical-map}.png`. No real capture/write, native musical action, or playback was exercised. The broader acceptance checks below remain pending; use a dedicated test project and scratch project when ready.

1. **Lifecycle/layout:** run `reaper/composition_main.lua`; open/collapse/close/reopen, resize, scroll each tab, switch themes, and verify labels, click targets, controls, focus, and legibility. The first graph frame may prepare layout.
2. **Offline palette/canvas:** on a fresh document, verify Opening motif, Answer, Harmonic field, an eight-beat two-voice Phrase A, Section A/B, and a 24-beat A–B–A flow. Create a palette and canvas tab, add a voice, drag material into it, reorder/move/duplicate clips, and apply transpose, reversal, inversion, timing, and rests. Confirm repeated placements vary independently and rows play together. File a canvas as material and build another section from it. Select musical/detailed map nodes and return to their canvas. Edit source notes in Inspector / Stage; check dependent lengths. Older saved examples retain their original 4 → 8 → 16 → 16 chain. Use Inspector / Add / Gather for arbitrary actions and context/role controls.
3. **History:** inspect an earlier revision, compare changes, verify edits are disabled in history, create a branch, switch branches, restore as a new revision, save/reopen, and confirm alternatives remain available.
4. **Live setup:** use a fresh live document; link an authored source MIDI item and a separate output item with explicit field ownership. Save `.RPP` identities. Configure a stopped one-track/one-item/one-take scratch project, distinct from all linked projects, without initial markers. Activate the composition project before running actions; open the scratch take's MIDI editor for MIDI-section actions.
5. **Action dispatch:** replace the offline demo action with a known installed MIDI-safe action. Verify selection policy, Main/MIDI sections, synchronous completion, original-project restoration, and exact scratch restoration. For a deferred action, wait for it to finish before Finish Action; verify one dispatch, cancel/recover, and restart/resume behavior. Check missing/changed action errors.
6. **Responsive edits:** capture direct source edits once, then test monitoring. Change source length and timing; verify downstream musical lengths, arrangement ordering, and item boundaries. Manually edit an output and a source together; verify unrelated authorship survives and overlapping edits surface conflicts while old valid results remain.
7. **Capture scope:** include CC, text, sysex, flags, offset/rate and take-performance cases. Verify unowned item fields stay intact. Check manual links, pins, fixed-duration/range conflicts, missing items/tracks/projects, duplicate project IDs, and refusal of looped/pooled writable MIDI.
8. **Persistence/undo/recovery:** inspect native undo grouping and exact restore. Validate saved/reopened project identity and documents, scratch journal recovery, interrupted linked writes, later-edit protection, and force-recovery preimages. Avoid two simultaneous writers to one document; stale sequential sessions should report a file-change conflict.
9. **Form and purpose:** record the composition's dramatic plan in Intent / Review. Give stages formal roles and intent. In Connections, change sequence order, omit/reinclude an input, and insert silence before inputs and after the sequence. Verify durations, repetition behavior, and retained manual/pinned update policies. Confirm context/brief/review edits do not dispatch actions or replace MIDI.
10. **Listening and review:** link the selected realization to a playable MIDI item and use Listen in Project Context with its project stopped. Verify the correct project starts from the linked item's position, even with another tab active. Stop the pass; confirm history and an empty workspace still expose Stop Listening. Test inactive/missing takes and uncaptured edits. Save a keep/revisit decision and notes, change the source, and verify a fresh review is requested. Save/reopen and inspect historical reviews. Confirm window close/document open/host switch stop an app-started listening pass, and unrelated transport or recording is left alone.

Record REAPER/ReaImGui/stackedit versions, action IDs, reproduction steps, expected/actual results, and any screenshots or saved test fixtures when reporting a problem. This checklist is not a claim of host compatibility or acceptance.

### Manual Pipeline Checklist

Requires ReaImGui 0.10 or newer and the sibling `stackedit_reaimgui` checkout, or `REAFORM_STACKEDIT_ROOT` pointing to its repository directory. Run `reaper/pipeline_main.lua`. These host checks are left to the user:

1. Open, collapse/expand, close, and reopen the window. Allow a frame for the graph's initial layout; confirm Generate → Transform → Evaluate appears and node clicks change the inspector.
2. With the default serialism/retrograde settings, run Generate, then Transform, then Evaluate individually. Confirm later stages are disabled before their inputs exist. Inspect the generated row, reversed row, and evaluation.
3. Change Transform to `serial.inversion`. Confirm Generate stays successful while Transform/Evaluate become stale, old results remain inspectable, and Evaluate cannot consume the stale transform. Rerun Transform and Evaluate.
4. Apply a Generate parameter object such as `{"seed":42}`. Confirm all stages become stale; the placeholder generator may ignore seed musically. Invalid JSON and non-object parameters should report errors without changing settings.
5. Use **Run Pipeline**, then inspect earlier runs. Confirm previous objects remain available and the new output IDs differ.
6. Save to the displayed path. Change settings, then load that file. Confirm settings, selection, material, analyses, and run history return; restored results should be stale until rerun. Save/load here is separate from `.RPP` persistence and loading replaces the shared ReaForm registries.
7. Choose an incompatible ruleset for Transform or Evaluate and run. Confirm the error is visible and no downstream stage executes. Rulesets without transforms should require another selection.
8. Resize, scroll long output, and switch REAPER themes. Check graph labels, click targets, inspector controls, disabled states, and output legibility. Restore your preferred theme afterward.

Keep the original action GUI available. No REAPER interface acceptance is claimed by the automated tests.

### Manual ReaImGui Checklist

Requires ReaImGui 0.9 or newer. Run `reaper/gui_imgui.lua` through REAPER's script runner. The following checks are left to the user:

1. Open the window, collapse/expand it, close it, and run the script again. Check for script errors throughout.
2. Select **Serialism Basic Row**, generate, evaluate, cycle transforms, and apply a transform. Inspect each action's output. Evaluate and Apply Transform should be disabled until material exists.
3. Switch to another ruleset. Evaluate and Apply Transform should become disabled until you generate again. Rulesets without transforms should always disable Apply Transform.
4. Resize to a wide window and a narrow window. Controls and output should sit side by side when wide and stack when narrow; confirm buttons and output remain reachable.
5. Switch REAPER themes while the window is open. Confirm its palette updates and text, buttons, and disabled states remain legible; restore your preferred theme afterward.

The initial host run exposed a `BeginChild` argument error. The code now uses numeric flags and the versioned 0.9 binding, but host verification of the fixes remains pending. Keep `reaper/gui_main.lua` available until this checklist passes.

## Contribution Expectations

- Preserve the ruleset-driven architecture.
- Keep shared modules generic.
- Do not move counterpoint-specific assumptions into `reaform/core/`, `reaform/engine/`, or `reaform/utils/`.
- When adding a ruleset, prefer proving compatibility through the shared APIs instead of adding special-case engine branches.
- When expanding contracts, document the difference between current implementation and lockfile target state.

## Mandatory AI Edit Tracking Rule

When an AI agent edits any file in this repository, it must update both `DEVELOPMENT_PLAN.md` and `DEVELOPMENT_LOG.md` in the same change set.

Required minimum:

- `DEVELOPMENT_PLAN.md`: add or update status/next-step information that reflects the change.
- `DEVELOPMENT_LOG.md`: append a timestamped entry with files changed, summary, validation run (or `not run`), and next step.

Changes are considered incomplete if either file is not updated.

## Naming Guidance

- Use `ReaForm` in project-facing documentation and new code.
- Avoid counterpoint-specific generic names in shared layers.
- Keep domain terms scoped to the ruleset that owns them.

## Suggested Contributor Workflow

1. Read the root `README.md`.
2. Read [Architecture](architecture.md) for the current code shape.
3. Read [Status Against Lockfile](status-against-lockfile.md) before implementing lockfile-driven work.
4. Read [Persistence Migration Notes](persistence-migration.md) before changing persistence version fields or import behavior.
5. Read [Interactive Loop Plan](interactive-loop-plan.md) before starting workflow/controller or REAPER GUI work.
6. Update or add tests when changing shared contracts or engine flow.
7. Keep documentation aligned with actual file names and current behavior.
8. If an AI edits the repository, require updates to both `DEVELOPMENT_PLAN.md` and `DEVELOPMENT_LOG.md` before completion.
