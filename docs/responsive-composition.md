# Responsive composition

## Status and purpose

ReaForm's primary surface is the selected **B — Calm musical cards** node workbench: a searchable building-block library, a central graph, and a contextual inspector. Capture an idea in REAPER, develop it into related musical material in ReaForm, assemble phrases/sections/a piece, and refine MIDI manually in REAPER later. Open phrase and section graphs with a double-click or the inspector's Open Graph control; use breadcrumbs to return. These are views of the same dependency graph. Gather, develop, arrange, and orchestrate remain revisitable activities.

`reaper/graph_preview.lua` opens an independent, non-saving offline example matching that workflow. The normal `reaper/composition_main.lua` entry still restores existing documents; fresh documents use Evening Sketch, with an eight-beat motif, augmentation, an inverted repeat, a two-part phrase, two sections, and a 48-beat piece. This example has no native MIDI links or action dispatch. Opening an existing document does not convert or replace its material.

Select an idea and choose a library operation to create a source-linked node. The inspector saves transformation settings relative to its source; Auto update queues a rebuild after drawing, while manual mode provides Apply Changes and Revert. Bypass preserves the recipe. Output MIDI still requires an explicit writable link. Connect ports by clicking an output then an input, or use the Select / Connect tool. Parallel groups append inputs; sequence order and link policies remain available in Connections. Drag nodes or the background, scroll to zoom, and use Fit Graph or the clickable overview. Pan, zoom, and card positions remain session view state; the optional `graph_scope` on newly added nodes persists their membership in a nested view, independently of musical wiring.

Open / Setup and History retain document/host/recovery and revision tools. The inspector offers Selection, MIDI Links, Connections, Advanced, and Listen / Review. The earlier palette/canvas interface remains in secondary tools. Notation and piano roll previews are read-only. See [musical generation](reafux-migration.md) for generator recipes and limitations.

The implementation has automated coverage outside REAPER. A reference-guided redesign was visually checked in REAPER 7.86+dev1202: palette cards, Melody/Bass rows, clip inspector, A–B–A arrangement, and musical map. [Canvas](../output/screenshots/reaform-palette-canvas.png), [arrangement](../output/screenshots/reaform-section-flow.png), and [map](../output/screenshots/reaform-musical-map.png) captures show the actual window. The MIDI adapter, action workspace, playback, and broader host behavior have **not been validated live**. Existing action and Generate / Transform / Evaluate scripts remain available.

## Offline walkthrough

Run from the repository root with Lua 5.4:

```powershell
.\.tools\lua-5.4.0\lua54.exe examples/responsive_composition.lua
```

No REAPER APIs are loaded. The in-memory action doubles a motif's timing; the arrangement repeats it twice. A four-beat motif therefore produces 16 beats, and a six-beat motif produces 24. The walkthrough independently edits the source and adds a staccato marking to the output, captures both changes, injects a partially failing output write, verifies compensation, restores an earlier revision, switches branches, and reloads the saved document.

The resulting `composition_state_demo.json` contains immutable revisions, recipes, captures, provenance, and the failed attempt. Its item links are simulated identities. **Use this document in offline mode only.** An optional argument chooses another output path.

## Workbench controls

Run `reaper/composition_main.lua` yourself when ready for host testing. It requires ReaImGui 0.10 and `stackedit_reaimgui` at the default sibling path or `REAFORM_STACKEDIT_ROOT`. The public dependency module is `mermaid_reaimgui`. Distribution packaging and a pinned dependency release are still pending.

The initial document is `composition_state_session.json` beside `main.lua`. A fresh document uses the **Evening Sketch** graph example described above, constructed by `examples/graph_workbench.lua` with a private memory host and pure Lua operations. Reopening a document restores its saved host mode, with monitoring off; it does not replace that document with the example. Constructing or requiring the modules never dispatches native actions. The earlier palette example remains available through `example = "palette"` in a custom launcher.

The following table describes the secondary tools and shared controls, available through Open / Setup and the inspector:

| Area | Purpose |
| --- | --- |
| Palette & Canvas | Named palette and canvas tabs; reusable cards; simultaneous named voice rows; ordered clips; per-occurrence variations |
| Arrange Piece | Section cards and ordered piece flow; repeat, move, or vary individual section placements |
| Orchestrate | Select a canvas voice, set instrument description and range constraints, and explicitly link MIDI items |
| Composition Map | Click the musical hierarchy or enable the detailed recipe graph; open the selected material on its canvas |
| Inspector / Stage | Edit name, activity, musical scale, formal role, and intent; sketch source notes; inspect material/status/provenance; configure/run recipes and finish/cancel deferred actions |
| Inspector / Add / Gather | Create independent sketches, copies, and captures; add arbitrary actions, variations, and sequences with inputs from any activity |
| Inspector / Connections | Edit full graph connections, automatic/manual/pinned policies, sequence order, omission, and input silence |
| Shared Listen / Review | Listen in linked-project context, stop listening, and save keep/revisit/unreviewed decisions and notes for the selected realization |
| Inspector / Intent / Review | Record the composition's intent or dramatic plan and consult shared listening prompts |
| History / Compare | Inspect full earlier states and field changes; restore; create/switch branches |
| Inspector / MIDI Links | Explicitly link a selected MIDI item and choose owned fields, or unlink it |
| Project / Setup | Save/open documents, choose host mode and monitoring, configure scratch MIDI, and inspect/recover unfinished transactions |

Older demo documents and the offline durability walkthrough use an augment action that exists only in the memory host. In live mode, replace `_REAFORM_EXAMPLE_AUGMENT` with an installed action. The fresh graph and palette examples contain no such action. Live source editing takes place through REAPER actions or directly in linked MIDI items; pure variations can follow those sources.

Recipe parameters accept named JSON objects. A custom script can read its parameters with `GetProjExtState(scratch_project, "ReaForm", "action_parameters")`; the value is JSON. Native/custom actions that do not read this key simply use their own behavior. Relationships also expose advanced settings as JSON in the inspector.

### Palette, canvas, and piece flow

Create palette tabs with **+ Palette Tab**. **+ Material** creates an empty sketch, captures selected MIDI in linked mode, or copies the selected realization as an independent source. Edit sketch notes in **Inspector / Stage**. Palette cards reference canonical material; keeping a result in a palette does not make an independent copy.

Create canvas tabs with **+ Canvas Tab**, choosing Phrases, Harmony, Rhythm, or Sections. Each starts with a Melody row; **+ Row** adds another simultaneous voice. Drag palette cards onto clips to insert before them, or onto **+ Clip** to append. Selecting a palette card then pressing **+ Clip** also appends. Drag existing clips to reorder or move between rows. Clip widths reflect duration with minimum/maximum widths for readability; the canvas is a musical sketch surface rather than a piano roll.

Each placement has its own variation recipe and still follows its source. The right inspector supports chromatic transposition, retrograde, absolute-pitch inversion, duration ratio, repeats, trimming leading/ending rests, and silence before/after the result. Variations trim, transpose/invert, reverse, scale/repeat, then append rests. Raw MIDI reversal pairs note-on/off by channel and pitch; unmatched pairs or out-of-range pitches produce a conflict and preserve the previous valid result. Scale-relative transposition/inversion, harmonic voicing, ties, and cycle transformations from the reference utility are not implemented in this slice.

The recipe is a persistent set of **transformation settings**, rather than accumulated edits to the last output. The panel names its source and summarizes its saved settings. **Update MIDI automatically** starts enabled for the session. When a value changes, one queued change set applies that frame's edits after drawing; idle frames perform no commits or writes. Each successful settings change records a revision. Rebuilding always reads the source realization, so changing +3 semitones to +5 produces +5 relative to the source. Captured source changes reuse the saved settings; input observation remains opt-in under Project / Setup. Manual and pinned connection policies still govern propagation.

Turn automatic updates off to stage edits, **Apply Clip Changes**, or **Revert Pending Changes**. Re-enabling automatic updates applies pending edits. **Bypass transformations** retains the recipe but realizes its unchanged source; **Reset Transformations** clears transformation fields while preserving instrument/range/fixed-duration constraints and authored overlays. Reset also discards pending settings drafts. Historical inspection disables editing, and returning/restoring synchronizes controls with the selected recipe. A failed linked write rolls back the musical change and can be explicitly retried with Apply; idle frames do not retry it.

**Link Row MIDI Output** selects that voice and opens Inspector / MIDI Links. Choose an existing destination and its owned fields there. Settings update already linked writable clip/row/canvas/flow outputs through the normal guarded MIDI transaction; they do not create or link items implicitly. Note contents and item lengths update according to those ownership choices. The composition maps include saved setting summaries and bypass state. The automatic/manual editing preference is session UI state; the musical settings, bypass, results, and history persist in the composition document. Native update behavior remains covered by simulations, with live host acceptance pending; the December 4 screenshots predate these additional controls.

**Use Canvas As Material** files the whole simultaneous realization in the current palette. Place that card on another canvas to build a phrase/section hierarchy. **Arrange Piece** offers section-category canvases as cards and a separate ordered flow; the same section can occur repeatedly with independent variations. **Composition Map** collapses placement proxies to emphasize musical connections. **Show individual clip transformations** reveals every actual recipe node. Shared references remain visible as shared connections, rather than duplicated containment trees.

Optional `sketchbook` metadata stores palette membership, named pages, row membership, categories, and the piece-flow ID in version-1 composition states. Graph nodes remain authoritative: clips are unique relations, rows/flow are sequences, and whole canvases are parallel combinations. Parallel duration is the longest voice; sequence duration is the sum of its included clips. Legacy documents open as a source palette and single-row sequence canvases without an opening revision. Adding a second voice creates a parallel parent while preserving historical pinned references. New documents containing parallel nodes require this implementation; older application versions do not understand that operation.

### Working across musical scales

Workspace describes the activity; musical scale and formal role describe the music. A whole section can be developed, a gesture orchestrated, or motifs arranged inside a phrase. Optional scale labels include gesture, motif, phrase, section, piece, rhythm, harmonic field, texture, process, and lyric. Formal role and musical intent are free text: for example, transition, climax, return, or "a quiet recollection of the opening." These labels describe purpose and do not supply audio or lyric-rendering algorithms. Changing these fields, moving a stage between workspaces, recording a review, or changing the composition brief records a revision without executing musical actions or writing MIDI.

**Add / Gather** supports independent exploration: a copied realization becomes a source whose future edits do not follow the original. New sources can begin in Orchestrate or Arrange as readily as Gather. For an unlinked source, **Add Note To Sketch** accepts pitch, start, length, velocity, and channel, extending the sketch length when needed. **Update Sketch Length** edits its duration; **Edit Source Data** offers advanced full-material JSON authoring, including arbitrary metadata and MIDI messages. Linked sources are edited in REAPER and captured. A selected-MIDI capture creates its new source and read-only link together. Adding an independent source leaves unrelated actions untouched.

Relationship stages offer repetition, timing scale, instrument/voice label, target track, range, and fixed-duration controls. Sequence stages offer repetition, fixed duration, and ending silence. **Connections** supplies numeric input order (ties use edge identity), inclusion, and silence before each sequence input. Omitted inputs contribute neither events nor duration and do not block the sequence when their upstream result is unresolved. Silence before included inputs repeats with the sequence; ending silence is appended once after all repetitions. Omitting every input creates a silent span of the chosen ending duration. The graph labels derivation and ordered inputs; scale labels do not imply containment relationships.

### Listening and revision

Listening requires an explicitly linked MIDI item in **Linked REAPER** mode. Choose a listening link and **Listen in Project Context**. ReaForm verifies the saved project/item/take identities, active take, ready realization, and captured item state, then starts that project's transport from the item's position. This plays the existing project, including its instruments and surrounding parts. It does not solo the item, load an instrument, change loop settings, or render offline audio. Stop the project's transport before a listening pass; use **Stop Listening** afterward. Only one app-started listening pass can be active, and stopping never targets an unrelated active tab or stops a recording. Stop remains available during historical inspection and in empty workspaces; opening another document, switching host, and normal window closure end an app-started listening pass.

Review decisions and notes persist with revision history. They reference a fingerprint of the assessed material; the interface flags subsequent changes or unresolved results for another review. Notes remain available rather than being discarded. A review may be recorded without playback, including offline. **Intent / Review** holds a shared dramatic plan and questions about recognizability, pacing, transitions, register, texture, and balance. Use **History / Compare** to inspect alternatives, branch, and restore. Reviews and prompts are composer judgments, not an automatic aesthetic scoring system.

Persisted phase IDs remain `materials`, `development`, `arrangement`, and `orchestration`; display labels are Gather, Develop, Arrange, and Orchestrate. New context, review, brief, and placement fields are optional additions to version-1 composition documents. Existing documents load without a migration.

GUI callbacks queue native work until after ImGui scopes close. The cooperative scheduler coalesces requests, separates preparation from publication, rejects superseded prepared work, and supports pause/cancel programmatically. It does not make blocking native actions asynchronous or interrupt a script already running inside REAPER.

Inspector material, provenance, and comparison views use bounded previews so full MIDI captures are not copied/formatted every frame. Event/change counts remain complete; revision documents retain all data.

## Linking real MIDI

1. Start with a separate composition document for live use. Switch **Editing host** to **Linked REAPER**. Existing links must be removed before changing execution hosts.
2. Select a stage and exactly one MIDI item with the intended active take in REAPER. Use **Link Selected MIDI Item**. Source stages receive observed source links; other stages receive explicit writable output links. Save the `.RPP` project so its ReaForm project identity persists.
3. For an output, choose whether the app owns contents, duration, position, and track assignment before linking. Linking authorizes future automatic writes to those fields. Default ownership is contents and duration. Linking an already generated output may immediately realize it into the selected item.
4. Use **Capture Linked Edits Once** after editing, or opt into **Monitor linked MIDI**. Monitoring debounces edits, captures simultaneous changes together, and suppresses app writes and selection-only changes.
5. Before an automatic overwrite, the complete MIDI stream and relevant item/take state are captured. Unobserved external changes, missing GUIDs/projects/tracks, duplicate identities, or mismatched source captures block publication.

Project, item, and take identities are checked on every operation. There is no fallback to whichever project happens to be active. Duplicate project identities, such as concurrently open copies of an `.RPP`, must be resolved by the user. Looped items and pooled/shared MIDI are not supported writable targets; make them independent first. Automatic source links are read-only. An explicit whole-composition restore also restores captured source MIDI.

## Action workspace

Live actions require an explicitly configured, dedicated scratch project containing **one track, one item, one MIDI take**, initially without project or tempo markers. Stop its transport. The scratch project must differ from every linked composition project. ReaForm never creates/closes tabs or guesses action IDs to make a workspace.

Select the scratch MIDI item and choose **Use Selected MIDI Item As Scratch Workspace**. Then activate the composition project before running stages. For MIDI-editor actions, keep a MIDI editor targeting the scratch take open. The adapter checks that editor's take before dispatch.

An action reference records its numeric/named identifier, Main/MIDI-editor section, automatic/interactive mode, selected event policy, capture scope, parameters, and completion policy. Scripts may be arbitrary; the app's musical vocabulary does not limit their MIDI edits.

- **Automatic** follows input changes; **interactive** waits for **Run Stage**.
- Numeric actions default to synchronous completion. Named commands default to external completion, since they may defer or open a UI. Set synchronous only for an action known to finish before returning.
- External completion stages the input and invokes the action once. Use **Finish Action** only after it has finished. Retries and restarts use the persisted ticket; they do not redispatch that action.
- **Cancel Pending Action** restores the scratch preimage and records cancellation. Finish or cancel before changing workspaces, hosts, connections, documents, restoring, or switching branches.
- If the composition could not record a pending action, use **Inspect Scratch Journal**, then **Cancel And Recover Scratch Action**. Reopen the original document/path so it finds its journal.

The workspace journals its full track preimage, MIDI capture, timing/context, ownership ticket, and completed result next to the document as `.workspace.json`. Another app session cannot claim a scratch project while an action owns it. Completed captures are cached so a failed composition commit can retry without accidentally capturing the restored scratch preimage. Restoration returns the originally active project.

The initial capture boundary covers MIDI bytes, take performance properties, item position/duration, and track assignment. Track/FX, structural, or timing changes detected outside that scope cause a conflict and scratch compensation. The provider is an isolation aid for project-local actions, **not a security sandbox**: arbitrary scripts can affect global state, other projects, files, or deferred work outside these captures. Broader side effects are not universally reversible. Choose actions appropriate to the declared MIDI scope, and finish or stop deferred scripts before cancelling their workspace.

## Authorship, versions, and conflicts

Each successful change set stores a complete immutable composition state plus recipes, input/output provenance, and captured MIDI write preimages/results. Failed writes retain their attempted candidate and diagnostics. Restoring creates another revision; it never deletes intervening work. Branches preserve alternatives. Branch switching synchronizes the bindings recorded by that branch; items linked only on another branch are left untouched.

Manual edits become arbitrary three-way data patches against their generated base. They support additions, deletions, timing, pitch, CC/text/sysex, flags, and nested metadata, rather than an app-specific list of edit tools. Unrelated incoming changes merge. A conflicting field or missing event identity preserves the previous valid output and highlights the affected path. Stable IDs and globally unique content matches preserve identity when possible; ambiguous duplicate events receive new identities and diagnostics. The core accepts explicit identity mappings; the initial GUI does not yet provide a mapping editor.

Use **History / Compare** to inspect the before/after/incoming data. Create a branch before resolving an important conflict. **Use Incoming Result** removes that stage's authored overlay and recomputes from its inputs. Explicit event mappings and more granular conflict resolution are future GUI work.

Automatic links follow changes. Manual links become stale until explicitly run. Pinned links consume the recorded historical realization and ignore later source changes. Sequence inputs are ordered by edge order/identity and their lengths add; repeats multiply length. Fixed-duration and instrument-range settings flag conflicts. The orchestration example currently adds instrument metadata and supports range/track constraints; it does not install instruments or perform a full musical orchestration algorithm.

## Persistence and recovery

Composition documents are independent of both `.RPP` saves and the earlier pipeline's registry snapshot format. The new workflow keeps per-document state and does not replace the shared legacy registries. Save `.RPP` projects and their ReaForm documents together.

Writes use a verified temporary document, a predictable `.backup` during Windows replacement, and an integrity checksum. If the primary path is absent after interruption, loading can recover its verified backup and reports a warning. Keep any retained recovery files until the document is safely reopened and saved. Checksums detect accidental changes; they are not cryptographic authentication.

With autosave enabled, a write-ahead record is durable before linked MIDI changes. Final revision persistence occurs before advancing the in-memory head, within the same undo group. Failure compensates writes in reverse order. If compensation fails, the app blocks further writes and retains recovery snapshots. Recovery checks for later edits; forced recovery first journals the newer state before replacing it. Restarting an interrupted commit exposes its journal for recovery.

Autosave also compares the last known disk document before replacing it. A stale second session receives an external-change error and can save elsewhere to preserve its candidate/attempt journal. This is optimistic conflict detection, not a cross-process file lock; simultaneous writer races and network-filesystem durability still require a stronger locking/storage design. Use one writer per document.

Revision history stores full snapshots without compaction or pruning in this first implementation. The processor caps individual materials/expansions at 100,000 events and repetitions at 10,000, reporting a conflict before an oversized expansion. Long sessions and large MIDI data still need profiling. Audio, envelopes, FX/routing, linked-item deletion/recreation, branch merging, old-format import, and host-aware UI polish remain future work.

## Implementation map

| Boundary | Modules |
| --- | --- |
| State and identity | `composition`, `composition_graph`, `composition_workspace`, `composition_canvas`, `material`, `revision_store`, `ids`, `utils/data` |
| MIDI/action contracts | `action_reference`, `midi_snapshot`, `midi_binding` |
| Execution/publication | `relational_engine`, `write_transaction`, `composition_scheduler` |
| Workflow/persistence | `composition_workflow`, `document_file` |
| Offline host | `reaform/hosts/memory_host.lua` |
| Native adapter/workspace | `reaper/midi_host.lua`, `reaper/midi_workspace.lua` |
| Presentation | `composition_presenter`, `reaper/composition_main.lua`, `reaper/composition_canvas.lua`, `pipeline_graph`, shared theme/API modules |

`main.create_composition(options)` and `main.load_composition(path, options)` expose the new workflow lazily. `prepare` produces a private guarded plan, `commit` publishes it, `discard` aborts it, and `apply` performs both. `run`, `observe`, `cancel_action`, `restore`, `branch`, `checkout`, `compare`, `recover`, and save/load are the main controller operations.

See the [automated coverage and user-owned manual checklist](testing-and-contributing.md#responsive-composition-validation).
