# Musical Material and Property Specification

Version 1 | ReaForm Composition Workbench

The [property reference](material-properties.md) gives the name, definition, origin, shape, unit, range and dependencies of every registered output. The [six-card guide](six-card-workbench.md) covers the surrounding workflow.

## Choosing an output

| I want to... | Use | Result |
| --- | --- | --- |
| Hear or write the current phrase | Material | The current realization, including intentional musical edits |
| Guide another operation with one feature | Show properties, choose a property, then connect it | A named view, checked against the receiving port |
| Preserve the source bytes separately | Connect MIDI unchanged, then click the Material input on an Output card | The captured file or REAPER event stream when available |

For example, import a MIDI file as a Source, apply Transpose and create two Output cards. Connect Material from the transformation to one. On the transformation choose **Connect MIDI unchanged** for the other. Export to two new .mid paths. The first file follows the transposition. The second reproduces the original file including the original track structure and metadata. For the clearest source provenance, the unchanged branch can also start directly on the Source.

## 1. Material model

A musical realization has a nonempty string identity, a nonnegative duration in quarter-note beats and a sequence of up to 100,000 events. Every event has a distinct string id, a kind and a start relative to the material. The same model accommodates a note, a rest-only span, a phrase or several simultaneous parts.

| Representation | Contents |
| --- | --- |
| Structured note | Start, sounding duration, pitch, optional velocity, channel and annotations |
| Opaque REAPER event | Relative start, exact message bytes in hex, flags and selection state. Empty messages are legal |
| Assigned context | Optional key, meter, instrument, harmonic context, tempo, grouping and voice annotations |
| Original payload | Optional midi_source with format and exact bytes. Native streams also carry PPQ resolution, origin and source length |
| Analysis | Named readings and a separate assessment of the current realization |

The read model is versioned independently of existing documents. Source identity, automatic, manual and pinned links, recipes and saved rule policies remain in the composition. Property access does not migrate or rewrite them. Musical definitions live in the ruleset package. The core generation algorithm receives no property-specific musical rules.

### Exact MIDI transport

A REAPER stream and a Standard MIDI File have different encodings. Byte identity is defined within the same encoding.

- **Standard MIDI File.** Import accepts formats 0 and 1 with positive PPQ timing up to 16 MiB. The working projection merges tracks by beat and pairs channel notes. If pairing fails the channel messages remain available as events. The original bytes retain track chunks, running status, tempo, text, SysEx, release velocities and event encoding. Export an unchanged file to a new .mid or .midi path. Edited Material export constructs a format 0 channel-event file at 960 PPQ.
- **REAPER.** Original capture retains the packed event buffer including delta offsets, order, flag bytes, auxiliary messages, releases and empty events. For an exact linked write, use a destination with matching PPQ resolution and origin, and grant contents ownership. ReaForm checks the resulting bytes and uses the existing transaction recovery on a mismatch. A changed terminal event or selection flag fails strict verification. Normal Material writes retain the previous compatibility checks.
- **Raw file.** Use a new .reapermidi path to save the native event buffer, independent of the project. This is a binary buffer. Its PPQ geometry is stored in the composition. Keep the composition with it.
- **No original bytes.** Generated and manually authored notes have no source file. Their MIDI view is a rendering of the current events at 960 PPQ, origin zero. A new layer or sequence can combine several streams. Connect each original separately if you need every source unchanged. On a single-input transformation that carries a source payload, MIDI continues to expose that original.
- **Conversion.** Use Material to move between file and native encodings, edit notes or change the timing grid. Exact mode rejects incompatible destinations. The event payload excludes instruments, FX, project routing, transport and item geometry. Old documents without a captured payload cannot reconstruct discarded bytes.

## 2. Taxonomy

There are 48 named outputs across Streams, Pitch, Time, Expression, Texture, Structure, Context and Analysis. Material and MIDI are the two whole streams. The other 46 are views. Each name has one primary family and one origin. Related views can share facts. For example, Onsets and Durations describe components of Rhythm.

## 3. Interpretation of events

Notes sort by attack, breaking ties by event order. A velocity-zero MIDI note-on is a release. Pairing uses the oldest outstanding attack for the same channel and pitch. Projections leave original event order intact. A broken pair prevents note-based analysis. Exact MIDI routing directly from the source remains available.

For pitches 60, 64, 62 at beats 0, 1 and 3, Pitch class is [0, 4, 2], Intervals is [4, -2], Contour is [1, -1] and Attack spacing is [1, 2]. A gap between release and the next attack contributes a rest only when no other part sounds. Density counts attacks, including simultaneous chord members.

## 4. Types, dimensions and missing values

Positions and lengths use beats. A take offset can put an attack before beat zero. Pitch 60 is middle C. Structured channels run from 0 to 15 internally and appear as 1 to 16 in channel controls. Numeric data must be finite. The reference gives element ranges.

For N attacks, attack views have N entries and transition views have at most N-1. Vertical views have one entry per distinct attack time. An empty range has no endpoints. Missing spelling uses an empty string, and missing note annotations use false to preserve index alignment. Missing contextual and structural views are empty. Zero denominator articulation uses false. An unassigned meter produces no metric positions. Interpretations may coexist with missing assignments.

## 5. Dependencies and recalculation

Edit the source, a recipe or an assignment. Derived properties are read-only projections of the resulting realization. For example, a pitch edit affects pitch classes, intervals, contour, register, collection, range, vertical pitches, spacing and voice motion. A change to the pitch value alone leaves onset times intact. Timing edits can reorder attacks, so a newly realized take is read in its new order. The dependency table identifies formula inputs. It is not a substitute for event reordering.

The inspector refreshes its preview with the selected property and revision. Existing wire policies determine when the consuming card updates. A pinned revision keeps its earlier data. An original MIDI payload remains independent of edits to the projected notes.

## 6. Polyphony and hierarchy

Use voice_id or voice on an attack for an explicit part identity. Two voices can share a MIDI channel and one voice can span channels. Unassigned notes contribute to the sounding texture. They do not create inferred voices. Voice motion follows each identified voice separately. Ordinary Intervals follows total event order.

A vertical snapshot includes simultaneous attacks and earlier notes whose releases are later than the current attack. Vertical sets retain doublings. Voice spacing sorts pitches and uses adjacent differences. Vertical intervals uses all pairs. Expansion is bounded at one million distances per read and marks unavailable entries beyond that limit.

A structural span uses id, start, duration and optional parent. Intervals include the start and exclude the end. A child must fit inside its parent. The hierarchy reader rejects duplicate IDs, missing parents and cycles. Group membership in the graph is a separate visual feature.

```json
{
  "sections": [{"id":"A","start":0,"duration":8}],
  "phrases": [{"id":"a","parent":"A","start":0,"duration":4},
              {"id":"b","parent":"A","start":4,"duration":4}],
  "assigned": {"Key":"D minor","Meter":"4/4"},
  "interpretations": {"tonality":{"key":"F major","confidence":0.6}}
}
```

This fragment illustrates optional metadata on a material record. Fixed meter uses a positive numerator and denominator, with beat zero at the first downbeat. A meter change map, inferred phrase segmentation and automatic voice separation are outside this version.

## 7. Port compatibility

| Consumer | Accepted connections |
| --- | --- |
| Analyze / Inspect property | Every named view. Material is the underlying input and the selected view is reported |
| Combine properties | Pitch to Pitch, Rhythm to Rhythm, Velocity to Dynamics |
| Follow | Material to the subject and the corresponding named guide to Pitch, Pitch class, Intervals, Contour or Velocity |
| Output | Current Material or explicit MIDI to its Material port |
| Generator and ruleset evaluation | Their existing material roles, including the reference line where required |
| Control assignment | Supported parameters through the target inspector |

A plain Material connection can supply the receiving operation's normal view. An explicit incompatible property is rejected. A published property keeps a reference to the underlying musical object. Existing graph cycle and workspace checks apply.

## 8. Alignment and transformation

Follow operates on attack indices for Pitch, Pitch class and Velocity, and transition indices for Contour and Intervals. Indices below are one-based. The subject has N positions, the guide has G values and i is the current position.

| Alignment | Guide selection |
| --- | --- |
| Cycle | Repeat in order using 1 + ((i - 1) modulo G) |
| Stretch | 1 + floor((i - 1) times G / N) |
| Time | Scale subject beat by guide duration divided by subject duration |
| Beat | Use the subject beat without scaling |
| Exact | Require N = G, then take i |
| Phrase | Map relative position inside a subject phrase to the same ordinal guide phrase. Both need explicit spans |

Timed selection uses the latest guide onset at or before the mapped time, clamping to the first or last available value. Phrase selection requires a unique containing subject phrase. Empty guides fail. The first subject note anchors interval and contour transforms. Pitch class chooses the nearest matching pitch, breaking a tritone tie downward. Contour uses direction and the subject's interval magnitude with a minimum moving step of one semitone.

Supply applies the target. Require checks equality and reports the first mismatch. Influence moves the current value toward the target by the selected percentage and rounds to the nearest integer with half steps rounded up. Zero retains the subject, and 100 reaches the proposed target. These policies belong to the Follow transformations. They do not weaken a generator's hard rules.

## 9. Origin and precedence

| Origin | Authority | Example |
| --- | --- | --- |
| Intrinsic | Captured or authored events | Note 64 at beat 2 |
| Derived | Deterministic calculation | Pitch class 4 |
| Assigned | Composer or originating provider | D minor |
| Interpreted | A named analytical reading | F major with confidence 0.6 |

For Key, Harmony, Meter, Tempo and Instrument the named field in assigned takes precedence over its legacy field. A separate interpretations map may disagree with either. The current assessment is shown alongside these readings in the inspector. It cannot overwrite an assignment, the musical events or MIDI. Analysis conclusions only exist when supplied or computed by an available provider.

## Implementation and verification

The [registry](../reaform/rulesets/material_spec.lua) defines the contract. The [view reader](../reaform/rulesets/material_views.lua) computes projections. The [port adapter](../reaform/rulesets/card_ports.lua) handles compatibility and original payload selection. Run `scripts/material_reference.lua` from the repository root to refresh the catalog.

[Contract tests](../reaform/tests/test_material_spec.lua) include file and native replay, edited exports, compound texture, hierarchy, alignment and independent interpretations. The [native check](../scripts/reaper_material_check.lua) requires the dedicated empty output/material-fixture.rpp in a separate REAPER instance. It verifies the actual packed bytes and restores the destination. It leaves the temporary project unsaved.
