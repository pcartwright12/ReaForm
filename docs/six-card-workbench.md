# The six-card workbench

Restart the Composition script to see the new library. Open Composition Graph. Source and Generate have dedicated pickers. Choose Transform, Analyze, Control or Output in the operation picker, choose the technique below it and click the plus button.

| Card | Start here | Result |
| --- | --- | --- |
| Source | Choose Custom MIDI, REAPER MIDI item or MIDI file | Material with property views |
| Generate | Choose a generation ruleset and optionally use the selection | Material governed by that recipe |
| Transform | Select the primary subject and choose a transformation | Derived material, with any additional inputs named on the card |
| Analyze | Select Inspect property, Pitch and intervals, Rhythm and texture or a generator policy | Original notes and findings |
| Control | Choose Numeric control | One value, a repeating pattern, a curve or seeded choices |
| Output | Select the finished material and choose MIDI destination | A terminal card for a REAPER item or a new MIDI file |

## Transform a selection

Select a source or another card with material, choose **Transform**, choose a family or **All transformations**, pick a technique and click **+ Transform**. Edit the inspector and click **Apply settings**. A beat is a quarter note. Use **Material** for the edited output. **Connect MIDI unchanged** still routes the original payload when one was captured.

Choose **Transform controls** in the inspector to [select notes, vary strength and probability, preserve properties, automate a parameter, iterate or morph between branches](transform-controls.md). These controls are available on all 82 techniques. Apply the technique settings before editing the shared controls.

See the [six additional families](transformation-coverage.md) for thematic development, rhythm, harmony, performance, orchestration and constraints. **Elision** and **Interleaving** need a **Second** input. **Structural alignment** and **Motif distribution across structural anchors** need a **Guide**. Choose those inputs in the inspector. The techniques below are under **Core transformations**.

### Reorder and develop a motif

| Technique | Controls and behavior |
| --- | --- |
| Pitch rotation | Rotate pitches through the existing notes. +1 brings the second pitch first and wraps the first to the end. Negative shifts rotate the other way. Velocities, channels and timing stay in place. |
| Rhythmic rotation | Rotate note lengths and the spacing between attacks while keeping the pitch order. Simultaneous notes stay together. |
| Permutation | Choose **Whole attacks**, **Pitches** or **Rhythm**. Use **Shuffle** with a repeatable seed or **Custom** with each one-based index exactly once. For three entries, `3 1 2` places the last first. Whole attacks move chord tones, lengths, velocities and following gaps together. |
| Interval expansion | Fix the first or last note and multiply each successive semitone interval by a factor from 1 to 127. A factor of 2 turns C4–D4–E4 into C4–E4–G♯4 with the first note fixed. |
| Interval compression | Choose the same anchor and a multiplier from 0 to 1. A factor of 0 collapses all pitches to the anchor. Both interval techniques round each step to the nearest semitone, with ties away from zero. |
| Modal remapping | Choose source and destination tonics and scales. Corresponding degrees move together. Chromatic notes can keep their alteration above the lower degree, stay at their absolute pitch or move to the corresponding lower degree. The destination key becomes the assigned key. |
| Pitch-class substitution | Replace one pitch class across all octaves. Choose the nearest match (ties upward), or force the change upward or downward. All other pitches stay fixed. |
| Melodic interpolation | Insert up to the requested number of distinct chromatic passing notes between successive pitches. The notes share the first note's sounding time up to the next attack. Rests and original attack positions stay in place. Repetitions and semitone steps are unchanged. |

**All notes** processes pitches in onset order, breaking ties by event order. **By voice** processes each voice ID separately and falls back to MIDI channel for unassigned notes. For simultaneous notes, interpolation needs separate voices or an extracted line. Out-of-range pitches cause a conflict.

For rhythmic operations, each distinct onset begins a slot ending at the next onset or clip end. Leading silence stays fixed. When chord sizes differ, rhythm-only edits take lengths in note order and cycle through the incoming lengths as needed. Controllers stay at their original times. Pitch-only permutations count individual notes, while rhythm and whole-attack permutations count slots.

### Shape the material and its performance

| Technique | Controls and behavior |
| --- | --- |
| Diatonic transposition | Choose tonic, scale and signed steps. In C major, +2 maps C to E and E to G. Chromatic notes retain their alteration above the lower scale degree. Available scales include major, natural and harmonic minor, Dorian, Phrygian, Lydian, Mixolydian and Locrian. |
| Fragmentation | Enter a zero-based start and length in beats. Notes crossing the window are clipped, and the selected span starts at zero. The fragment stops at the end of the input. |
| Rhythmic displacement | Positive values insert silence before all events. Negative values move events earlier and trim anything before zero. The clip duration changes by the offset. |
| Quantization | Choose grid size in beats, strength from 0 to 100%, and onsets alone or onsets and releases. A grid of 0.25 means sixteenth notes. If both ends snap to the same point, the note gets one grid unit. |
| Ornamentation | Pick an upper neighbor, lower neighbor or turn. Set the distance in semitones, minimum duration and note spacing. The pattern divides the original duration equally. Counting starts at the first attack, including individual chord tones. |
| Melodic variation | Choose tonic, scale, seed, probability per note, maximum scale steps and whether to protect the first and last notes. A fixed seed repeats the choices. |
| Articulation shaping | Scale each note's duration or the distance to the next distinct attack in its voice. Unassigned notes use their channel. The last attack uses its original duration. Values above 100% can overlap notes. |
| Independent voice manipulation | Select by MIDI channel (1–16), voice ID or inclusive MIDI pitch range. Extract, mute, transpose or assign an ID. Selection affects notes and their paired releases. Other messages remain in the material. |

For example, to edit the top register of a single-channel chord passage, select **Independent voice manipulation → Pitch range**, set the lower bound to 60 and choose **Assign voice ID**. Enter `Upper` and apply. Add another instance, select **Voice ID**, enter `Upper` and choose **Transpose**. The notes keep their identity if they cross the original pitch boundary. This is an explicit selection, so crossing voices may require separate source channels or authored IDs.

For a worked example with multiple voices, see [Transformation coverage](transformation-coverage.md).

## Make and reshape a phrase

1. Choose **Source > Custom MIDI > + Source**. Select **Edit MIDI** and add notes by pitch, start, length, velocity and channel. The card uses beats and channel numbers 1-16. Use Advanced for full source editing. For an observed item choose REAPER MIDI item in linked mode and edit the original in REAPER.
2. Choose **Generate > Cantus firmus** and press **+ Generate**. Use **Show properties** to inspect its contour. Property views work on ordinary note events and paired MIDI messages. Inspect property in Analyze gives the selected output a separate pass-through card.
3. Select the original phrase. Choose **Transform > Follow Contour** and add it. Connect the cantus output to Contour. For an explicit property wire, select the cantus, open Show properties, choose Contour, click **Connect Contour output**, then click the Contour input on the transformation. The Material port takes the phrase.
4. Select the transformation. Choose Supply to impose the direction while preserving each original interval magnitude where possible. Influence interpolates toward the proposed pitches by percentage, rounding to MIDI pitches. Require checks the original and reports a conflict on mismatch. Click **Apply relationship**. Cycle wraps around the guide. Stretch distributes guide positions across note indices. Time aligns guide onsets by relative elapsed time. Beat uses absolute beat positions, Exact requires equal counts and Phrase maps between paired phrase spans.
5. Choose **Analyze > Pitch and intervals** on the result. Change the interval limit and apply settings. The report counts adjacent intervals within the limit. Harmony labels and spellings in property views come from the underlying material when present. These views do not infer a key or functional harmony.
6. Choose **Transform > Shape velocity**. Add a **Control** and set Mode to Curve and Values to `55 110 80`. Apply settings. Reselect Shape velocity and pick the control in the percent menu. The curve interpolates equally spaced points over the phrase at note starts. Select Local to use the stored percentage again.
7. Select Shape velocity and add **Output > MIDI destination**. Compare its notes with the transformation. Nothing is published until you explicitly link an item or export.

## Property and control connections

**Show properties** lists [48 registered outputs](material-properties.md) with their definitions and units. Intervals follow onset order, using source order for ties. Vertical sets and polyphony are sampled at attacks. Use a single line for melodic contour work.

- **Analyze > Inspect property** accepts all displayed properties. **Transform > Pitch + Rhythm** combines two streams. The Dynamics variant accepts a Velocity wire. Follow techniques consume Pitch, Pitch class, Intervals, Contour or Velocity. A destination rejects incompatible explicit properties.
- **Define Material** publishes a result in this composition. Choose a property in Publish output to surface that property on a linked reference. The reference keeps the whole underlying material available. Use the Connect published button to route the declared property.
- **Control** uses a space- or comma-separated numeric list. Constant drives a seed, transpose, time ratio, repeat count, channel, interval limit or velocity percentage. Pattern, Curve and Random drive Shape velocity per note. Random uses its own seed. A control may drive several targets. Control links are assigned from the receiving inspector.
- Relationship settings affect Follow cards. Existing network generators retain their own internal solver, hard locks and weights. The outer graph still rejects cycles. An influence percentage here describes an interpolation, not a probability of acceptance.

## Groups and templates

Open **Manage groups**, check the member cards, enter a name and click **Group checked cards**. Double-click the collapsed group or choose its named tab. **All cards** returns to the workspace. Groups may be nested by selecting complete subsets. They do not add time, layer voices or rerun transformations. Use Layer Parts or Arrange in Sequence to set musical form.

The group manager lists incoming connections and output members. Use the input selector to retarget an unpinned boundary wire. To expose an internal parameter, place its Control outside the group and connect it before collapsing. Click an Out button to start a connection from a particular member. Ungroup removes the visual container.

**Save as template** stores a snapshot in the composition. Insert creates fresh card identities and internal edges. External inputs still refer to their existing sources. For shared live music publish the desired output. Template copies are independently editable.

For a portable template include the input sources and controls, remove historical pins and choose an unused JSON path. Export the desired revision by its numbered button. Import in another composition and press Insert. Project-specific definitions, references, canvas objects, REAPER actions and native MIDI bindings are excluded from portable reuse. Templates copy active recipes and source data. They do not copy branch history or alternative settings stored for inactive generators. Portable files are limited to 16 MiB.

## MIDI exchange and safety

Choose **Connect MIDI unchanged** on a source or a card that retains the original payload, then click the Output card's Material port. Export to a new .mid or .midi path for the original Standard MIDI File, or .reapermidi for a native event buffer. The original payload preserves auxiliary messages and encoding. Exact REAPER writes require matching PPQ resolution and origin.

Import accepts format 0 and 1 PPQ Standard MIDI Files up to 16 MiB. The editable projection merges tracks by beat and retains channel events. For edited output choose Material. Edited file export writes a new format 0 file at 960 PPQ. See [MIDI preservation and conversion](musical-material.md#exact-midi-transport) before changing formats.

For project output choose **Project / Setup → Linked REAPER**, connect material to **Output → MIDI destination**, and open the Output inspector.

- **Create MIDI item on selected track** uses exactly one selected non-master track in the active project.
- **Create MIDI item on new track** appends a track to the active project. Configure its instrument in REAPER.
- **Choose REAPER MIDI item** links an existing independent item. Verify ownership before linking because this can immediately overwrite owned fields.

Both creation buttons place a new, non-looping item at the edit cursor and write the material immediately. Each click adds a separate link. Later edits update MIDI contents and duration on all linked destinations while leaving the new item's track and position under your control. Use **MIDI Links → Unlink** to stop updates to an item.

## Existing documents

Previous operation keys, card IDs, named material shortcuts, rule profiles and edge policies still load directly. Compose, Layer and Sequence are Transform choices. Relate's two networks remain available under Generate and Transform. Evaluate is available in Analyze by choosing the relevant ruleset. See the [complete guide](ReaForm-Complete-Guide.pdf) for the six families on page 8 and Ruleset Studio on pages 33–38. Keep a separate copy before using a newer document with an older build.
