# ReaForm

[Musical Material and Property Specification](docs/musical-material.md) · [48-output reference](docs/material-properties.md) · [Exact MIDI transport](docs/musical-material.md#exact-midi-transport)

[Six-card workbench](docs/six-card-workbench.md) · Source, Generate, Transform, Analyze, Control and Output. Includes group templates, MIDI files and a worked example.

[Generic cards and ruleset switching](docs/generic-cards.md) · Change a generator while preserving its saved settings and recoverable input groups.

Try **Generate > Harmony network** or **Generate > Structural duet** in the composition workbench. The [Relationship Studio walkthrough](docs/relational-networks.md) covers dependent harmonies, live motif inputs, structural reduction, alternative takes and MIDI routing.

[Complete user guide (PDF)](docs/ReaForm-Complete-Guide.pdf) · The 75-page six-card edition includes annotated REAPER screenshots, Ruleset Studio, both relationship examples, arrangement and recovery. Compare Material and unchanged MIDI on pages 55–59 and look up all 48 outputs on pages 69–75.

[Quick start (PDF)](docs/ReaForm-User-Guide.pdf) · Follow the numbered screenshots to make a duet, edit rules in Ruleset Studio and save a personal preset.

### REAPER appearance

Composition, Ruleset Studio, Pipeline and the action window follow REAPER's active colors. The graph derives its card, wire and preview colors from that palette and adjusts contrast for readability. On Windows, ReaForm reads the active theme's label font from a plain or zipped theme file. It prefers `lb_font2`, then `lb_font`, then the first user font, timeline or item font. ReaImGui handles unavailable faces and supplies its default font when no usable setting is available. Switching theme files reloads the font. Reopen the script after editing the font in the same file. ScoreWright supplies its own music glyphs.

ReaForm is a Lua composition workbench for **capturing an idea in REAPER, developing it in connected musical graphs, and building phrases, sections, and a piece before detailed manual editing in REAPER**. The primary GUI follows the selected **B — Calm musical cards** concept: a searchable node library, a spacious central graph, and a contextual inspector. Connected material carries changes forward; history preserves authored edits and earlier realizations. The graph includes seeded musical generators with configurable evaluation rules.

The current implementation includes an offline example, a versioned relational engine, a stackedit_reaimgui workbench, and an injected REAPER MIDI/action adapter. Native REAPER acceptance covers the offline musical workbench. Live project editing has separate acceptance requirements.

## Generate and compare music

For combined species with two moving lines, [compare the verified Chapter 9 alternatives](docs/chapter-9-options.md) before changing a cantus, range or rhythm. The 1989 profile includes an optional [Phrygian cadence](docs/chapter-9-options.md#5-phrygian-cadences) for all five non-imitative pairs.

The [whole-exercise review](docs/whole-exercise-verdict.md) describes the new optional rhythms, alternative reductions, chorale pivots and historical variations, with six engraved scores and listening examples.

The [1989 six-phase review](docs/edition-verdict.md) covers optional paired motion, staggered answers, inferred reductions, phrase keys, integrated historical studies and twelve listening examples.

Choose **Historical voice leading** to generate a standalone exercise for any of Chapter 10's 20 analyses. The [listening guide](docs/chapter-10-listening.md) pairs each technique with a REAPER preview and a page reference.

Select a melody and choose **Imitative counterpoint**, **Prolonged counterpoint** or **Harmonize soprano**. The [advanced studies guide](docs/advanced-studies.md) covers multi-voice entries, structural reductions and phrase-level SATB settings. The original **SATB chorale** card retains its chord-list workflow.

New species and cantus cards use **Textbook v1**. Read the [chapter report and tested recipes](docs/textbook-verdict.md) for the strict downbeat policy, three-part planning ranges and known limits. Unversioned cards retain their previous downbeat policy.

Select **Salzer & Schachter (1989)** on both cards for the [edition-specific exercises and tested recipes](docs/edition-1989.md). The five previously range-limited plans now work at their original limits with automatic cadence direction in this profile. Combined species also offers **Two moving voices (chapter 9)**.

For every two-part species and three-part voice placement, the inspector can suggest a [verified minimum range adjustment](docs/textbook-verdict.md#minimum-range-adjustments). It checks changes to either or both limits, up to 12 added semitones in total. You decide whether to edit the limits and regenerate.

For three parts, enable **Plan for three voices** on a new cantus. Choose different ranks for the cantus and moving line, then generate. Add **Combined species** with the same ranks, tonic, mode and texture. Use seed 1 on that card. Turn on **Show written pitches and figures** to inspect every note. See [voice leading, ornaments and spelling](docs/textbook-acceptance.md#writing-a-study) for rhythm choices and examples.

See [musical acceptance and textbook coverage](docs/textbook-acceptance.md) for tested examples and audio. To create a fourth-species study, enable **Plan for fourth species** on a new Cantus firmus card and choose **Generate with settings**. Add **Fourth species** with the same tonic, mode and placement. Without planning, some references admit no strict partner.

In the graph library, choose **Generate → Cantus firmus**. With its card selected, choose **First species**. Play each card or connect both to a Layer to audition the duet. The species card contains just the new voice. Combined species includes all three voices.

Choose **Keep independent take** before changing the seed to preserve an alternative. Reselect the generator, choose **Regenerate with next seed**, then **Compare another result** to score the saved take under the current settings. Use **Configure rules** and **Generate with settings** to adjust the recipe. See the [migration audit, API, coverage and batch results](docs/reafux-migration.md).

Open **Ruleset Studio → Configure rules** on a generator card to experiment with thresholds and custom conditions. [Save personal presets, blend revisions and compare A/B previews](docs/ruleset-studio.md) before applying the draft.

## Responsive Composition Workbench

### Linked workspaces

Fresh graph sessions and `reaper/graph_preview.lua` open on **Motifs**. Choose **Phrases** to see Motif A provide pitch and Motif B provide rhythm for Phrase A. **Composition** retains the original Evening Sketch graph. Older sessions keep their existing graph in Composition. If Motifs and Phrases are empty, **Add Motifs + Phrases example** on the Motifs tab adds the example to the document in one revision. Use the preview to try it without saving.

1. Select a result, choose **Define Material**, name it and click **Publish to library**. The green terminal card is its definition. This publishes inside the composition only.
2. Switch to **Phrases**, **Sections**, or a custom tab created with **+**. Click a name in **Published Material** to insert a linked reference. Double-click the reference or choose **Open definition** to return. **Show reference** follows the link forward.
3. Select the pitch source and choose **Compose**. Click another card's white output and the amber **Rhythm** input, or select both sources in the inspector. Rhythm controls note timing, rests, length and default velocity. Pitch and optional Dynamics cycle in onset order, using event order for ties. Each note of a chord consumes one entry.
4. Define the result to reuse it elsewhere. **Linked** follows edits, **Pinned** keeps the current revision, and **Make independent copy** converts this reference to an editable source while keeping its downstream connections. A connection that would cause a cycle is rejected.

### Launch and editing

**Play** and **Loop** audition a ready node directly from its card or the Selection inspector. Use **Stop** on the playing card, **Stop Preview** in the toolbar, or Space in the focused graph window to stop. With playback stopped, Space plays the selected node. At small zoom levels use the Inspector. A changed loop restarts with the new material. Starting another audition replaces the previous one.

Direct audition requires SWS with CF_Preview. It renders the full node duration into a temporary mono WAV with a built-in synth, then sends it to the preview output independently of the transport. This works in offline examples and linked sessions without MIDI items, track setup or project edits. Preparation time increases with length and polyphony. It uses note timing, pitches, velocities and rests at the project tempo sampled at preview start. It ignores tempo changes, controller messages and track effects. For project instruments and automation, use **Listen in REAPER** on a linked item. Closing the window stops the preview and retries temporary file cleanup if the OS still holds a lock.

Use **Notation** or **Piano Roll** beside **Fit Graph** to switch all graph previews without moving nodes, changing selection or writing MIDI. Both views are read-only and show up to 64 notes from the first eight quarter-note beats. Piano Roll shows original timing on a beat grid with semitone rows. Each card fits its own pitch range.

Notation starts selected when the renderer-enabled ScoreWright SDK v1 is loaded. Otherwise Piano Roll is available by itself. Staff previews assume C major and 4/4, choose bass or treble by average pitch, and close short release gaps of up to 10% (at most 0.2 beats) before ScoreWright quantization. Dense passages may extend past the card. Take-specific notation marks are not imported.

The title bar shows **vYYYY.MM.DD.revision**. Restart the script to load edits. On launch, ReaForm compares the contents and paths of `main.lua` and Lua files under `reaform/`, `reaper/`, and `examples/`, excluding `reaform/tests/`. A changed snapshot gets one revision dated the day it first runs. Unchanged code keeps its number. REAPER stores this history locally per checkout, so numbers can differ between installations.

The entry script is **`reaper/composition_main.lua`**, requiring ReaImGui 0.10 and the sibling `stackedit_reaimgui` checkout described below. A fresh document starts with the private **Evening Sketch** example: an eight-beat motif branches into augmentation and an inverted repeat, two lines form a phrase, and two sections form a 48-beat piece. All example operations use pure Lua. Existing documents reopen instead of being replaced. To review the design independently of saved session state, run **`reaper/graph_preview.lua`**; it has no native links and does not autosave or save on close.

**Graph** is the default surface. Select source material, then choose a transformation in the left library. Cards show musical names, settings, duration, and readiness; the right inspector edits persistent settings relative to the source. **Auto update** queues edits after drawing; disabling it provides **Apply Changes** and **Revert**. Bypass retains the recipe, and Reset clears transformations. MIDI publication still requires an explicitly linked writable target.

Open phrases and sections with a double-click or **Open Graph** in the inspector; breadcrumbs return to a containing view or the whole piece. Drag cards to position them, drag the background to pan, scroll to zoom, and use **Fit Graph** or the clickable overview to navigate. Connect an output port to an input port with two clicks, or use the **Select / Connect** tool. Layered groups preserve their multiple inputs; sequences retain editable input order in **Connections**. Pan, zoom, and dragged positions are session view state. Loose nodes created inside a group retain their graph scope in the composition document.

**Open / Setup**, **History**, and the inspector's **MIDI Links**, **Connections**, **Advanced**, and **Listen / Review** sections retain the existing host, persistence, recipe, review, and recovery controls. Note editing stays in REAPER.

Actual REAPER capture of the new workbench: [Calm musical cards](output/screenshots/reaform-graph-workbench.png). Live checks covered rendering, nested navigation, selection, numeric input focus, and offline setting propagation; real MIDI/action/playback acceptance remains pending.

The earlier palette/canvas interface remains accessible from the secondary tools:

**Palette & Canvas** follows the reference Composition Utility's workflow: named palette tabs hold reusable cards; named canvas tabs contain voice rows with clips placed left to right. Rows play together. Drag material onto a row, move clips between rows, and vary each occurrence with transpose, retrograde, inversion, timing, repeats, and rests. **Arrange Piece** places sections into a repeatable flow. **Composition Map** shows material → voices → phrases → sections → piece, with an optional detailed recipe graph. Clicking a map node shares selection with the canvas and inspector.

Transformations are saved **settings on each placement**. **Update MIDI automatically** is enabled initially: changing a value queues a rebuild from the source and updates connected realizations and explicitly linked writable MIDI outputs. Turn it off to stage edits and use **Apply Clip Changes**. Bypass retains the settings while passing through the source; Reset clears transformation settings. Source material and other placements keep their own state. **Link Row MIDI Output** opens the existing explicit MIDI-link controls.

**Orchestrate** assigns voice descriptions, range constraints, and explicit MIDI links. **Inspector** retains stage recipes, musical purpose, source-note editing, the advanced Connections editor, and arbitrary action references. **Project / Setup** holds document/host settings, monitoring, and scratch/recovery controls. Activities and musical scale remain independent; no fixed phase order is required.

Shared **Listen / Review** controls play a linked MIDI item in its REAPER project context and save decisions and revision notes against the assessed realization; changed or unresolved material is flagged for review. **Intent / Review** records the piece's dramatic plan and supplies listening prompts. **History / Compare** inspects revisions, restores as a new revision, and creates or switches branches. The document autosaves separately from `.RPP` projects.

In **Linked REAPER** mode, users explicitly link source/output MIDI items and choose ownership of contents, duration, position, and track assignment. Native/custom/script actions execute in a separately configured scratch project. Direct MIDI edits can be captured once or monitored; monitoring starts off. These host operations are implemented but have only been tested with simulated APIs.

Read [setup, behavior, architecture, and limitations](docs/responsive-composition.md) before live use. Palette/canvas, section flow, and map rendering were checked in REAPER 7.86+dev1202; real MIDI/action/playback acceptance remains pending. The original entry scripts remain available.

Actual REAPER window captures: [Palette & Canvas](output/screenshots/reaform-palette-canvas.png), [Arrange Piece](output/screenshots/reaform-section-flow.png), [Composition Map](output/screenshots/reaform-musical-map.png).

An acceptance walkthrough runs entirely outside REAPER:

```powershell
.\.tools\lua-5.4.0\lua54.exe examples/responsive_composition.lua
```

It demonstrates independent source/manual edits, relational propagation, partial-write rollback, restore, branching, and reload, then saves `composition_state_demo.json` for inspection.

## Current Status

Implemented today:

- Generic core contracts for `MusicalObject`, `Constraint`, `Transformation`, and `RuleSet`
- Canonical schema normalization helpers and in-memory registries for objects, relationships, analyses, rulesets, and profiles
- Transform registration and analysis-lens registration seams driven from saved rulesets
- JSON-safe persistence helpers for project, ruleset, and profile state
- Project-state import helpers that repopulate live registries from saved snapshots
- A top-level `main.lua` entry surface for loading rulesets, resetting state, import/export, and direct generate/evaluate/transform orchestration
- A workflow/controller layer in `reaform/workflows/session_workflow.lua` for GUI-safe actions and session state
- A minimal REAPER GUI entry script at `reaper/gui_main.lua` for ruleset selection, generate/evaluate/transform actions, and output inspection
- A Generate → Transform → Evaluate pipeline with per-stage rulesets/settings, explicit material flow, preserved run history, stale-result tracking, and save/load
- A pipeline GUI at `reaper/pipeline_main.lua` using the positional flowchart API from `stackedit_reaimgui` (manual REAPER validation pending)
- A composition DAG with four revisitable workspaces, independent musical scales and roles, source sketching/capture, realization reviews, isolated document state, arbitrary action references, authored overlays, immutable revisions, compare/restore/branch, and automatic/manual/pinned connections
- Debounced MIDI observation, exact raw MIDI snapshots, scoped transactional writeback, write-ahead journals, failed-write compensation, and restart recovery
- `reaper/composition_main.lua` with palettes, polyphonic canvases, independent clip variations, section flow, musical/detailed maps, stage recipes, history, MIDI links, and scratch/recovery controls
- Script-relative module path setup so `main.lua` and the test runner can execute under hosts like REAPER without requiring the repo root as the process working directory
- Version-aware persistence migration dispatch for project snapshots and persisted ruleset state, including real `v1 -> v2` upgrades and clear rejection of unsupported future versions
- Directory-level `ruleset.lua` wrappers for the placeholder ruleset families
- Stricter ruleset/profile schema validation for optional arrays, settings tables, versions, and analysis-lens entries
- Formal execution-state tracking for persisted-only rulesets and transforms, with clear non-executable runtime failures
- Formal `EvaluationContext` and `EvaluationResult` contracts for shared evaluation flow
- Shared engine entry points for generation and evaluation
- Placeholder rulesets for counterpoint, serialism, neo-Riemannian work, Schenkerian reduction, and custom extensions
- A small test suite proving cross-ruleset behavior, packaging entry points, persistence round-trips, and the new lockfile-alignment seams

Not implemented yet:

- Module-layer workflows and the broader multi-engine architecture from the lockfile
- Richer REAPER GUI presentation and UX refinement beyond the first interactive loop
- Advanced generation or analysis workflows
- Live acceptance of the new MIDI/action adapter and ReaImGui composition interface
- Audio, automation, FX/routing capture, semantic orchestration, branch merging, and dependency distribution

## Earlier Generate / Transform / Evaluate Prototype

Run `reaper/pipeline_main.lua` as a ReaScript with **ReaImGui 0.10 or newer**. It loads `mermaid_reaimgui` from a sibling `stackedit_reaimgui` checkout by default:

```text
Programming Projects/
  ReaForm/
  stackedit_reaimgui/lua/mermaid_reaimgui.lua
```

For another location, set `REAFORM_STACKEDIT_ROOT` to the dependency's repository directory, or pass `stackedit_root` to `PipelineGui.run(options)` from a launcher. The graph uses the library's native Lua builders; no browser renderer is involved. The older action GUI continues to use its separate 0.9 binding.

The initial example uses serialism and retrograde. Click a stage to choose its ruleset, choose a transform for the Transform stage, or apply named parameters as a JSON object. **Run Selected Stage** requires a current upstream output; **Run Pipeline** executes all three stages in order. Unsupported musical object types fail with an inspectable error.

Changing a stage's settings makes that stage and its dependents stale. Earlier outputs remain inspectable in the run-history selector. Every generated/transformed output gets a distinct object ID and provenance. Evaluation records target the transformed object. Parameters are passed to ruleset strategies; the placeholder rulesets may ignore settings they do not implement.

**Save Pipeline** writes a ReaForm project snapshot to the displayed path, initially `pipeline_state_session.json` beside `main.lua`. **Load Pipeline** restores the saved graph, registered material, analyses, and history; saved results are marked stale until explicitly rerun. Loading replaces the shared in-memory registries. These snapshots are independent of REAPER's `.RPP` project save.

The first version has three fixed stages and two fixed connections. Manual REAPER interface testing is left to the user; see the [pipeline checklist](docs/testing-and-contributing.md#manual-pipeline-checklist).

## Repository Layout

```text
main.lua        top-level shared entry surface and orchestration facade
reaform/
  core/       core contracts and validation entry points
  engine/     generic generation and evaluation entry points
  rulesets/   musical rulesets and legacy prototype families
  tests/      lightweight contract and behavior tests
  utils/      shared validation and result helpers
  workflows/  GUI-safe workflow/controller modules
reaper/        minimal REAPER-hosted GUI entry scripts
```

## Running Tests

From the repository root:

```powershell
lua reaform/tests/runner.lua
```

If `lua` is not on `PATH`, a local workspace runtime can also be used:

```powershell
.\.tools\lua-5.4.0\lua54.exe reaform/tests/runner.lua
```

The default runner executes 220 tests across 13 suites. Native MIDI/action and GUI tests use injected simulations. Add the actual dependency integration checks with a simulated ReaImGui host:

```powershell
.\.tools\lua-5.4.0\lua54.exe reaform/tests/runner.lua --stackedit
```

This runs 222 checks using the sibling dependency, covering the graph workbench, earlier prototype, workspace view model, branching connections, and musical/detailed canvas maps. An optional second argument supplies another `stackedit_reaimgui` repository path. It does not open REAPER or establish visual acceptance.

## Documentation

- [Architecture](docs/architecture.md)
- [Responsive Composition](docs/responsive-composition.md)
- [Status Against Lockfile](docs/status-against-lockfile.md)
- [Ruleset Authoring](docs/ruleset-authoring.md)
- [Testing and Contributing](docs/testing-and-contributing.md)
- [Persistence Migration Notes](docs/persistence-migration.md)
- [Interactive Loop Plan](docs/interactive-loop-plan.md)
- [Glossary](docs/glossary.md)
- [Development Plan](DEVELOPMENT_PLAN.md)
- [Development Log](DEVELOPMENT_LOG.md)

## Project Direction

The governing idea is simple: ReaForm is ruleset-driven. The shared engine does not define what counts as a line, row, triad, or valid transformation. Those meanings come from the active ruleset.

Counterpoint is intentionally only one ruleset among several examples in this repository. Its presence should not shape generic engine concepts, public terminology, or future shared-core contracts.
