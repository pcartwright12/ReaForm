# Transformation coverage

The Transform picker contains 82 entries. **Core transformations** holds the [previous 34](six-card-workbench.md#transform-a-selection). Six additional families contain the 48 techniques below. Choose **All transformations** to browse the whole list. Each technique works on Material. Extra input selectors appear in the inspector where needed.

The [shared Transform controls](transform-controls.md) work across all six families and the core techniques.

## Try a two-part passage

1. Start with a short single-channel motif. Add **Thematic development → Sequential development** with three statements and a two-semitone step.
2. Add **Harmony and counterpoint → Imitation**. Set the delay to two beats and choose a free MIDI channel for the answer.
3. Add **Constraints → Selective note locking and preservation**. Lock the first attack. Then add **Automatic violation repair** and choose a range that includes the locked note. The repair respects each voice independently.
4. Add **Expression and performance → Phrase-sensitive dynamics**. Use **Output → MIDI destination** to hear the result through REAPER. Set up the receiving instruments for both channels.

Beat values are quarter notes. MIDI pitches run from 0 to 127 and channels in the inspector run from 1 to 16. For pitch collections, C is 0 and B is 11. **Apply settings** records the recipe. If a setting conflicts with the source, inspect the message and adjust the setting before sending the result to an Output card.

## Thematic development

| Technique | Behavior |
| --- | --- |
| Extension | Append successive transpositions of the final N attacks. Total statements includes the source. |
| [Elision](#join-two-melodies-with-elision) | Connect **Second**. Match the boundary pitches, share one attack or overlap the two passages by a set number of beats. |
| Liquidation | Remove attacks from the beginning or end of each repeat until one remains. |
| Melodic reduction | In each voice retain endpoints, long notes and notes on the selected grid. |
| Sequential development | Repeat the full motif, adding the same semitone step at each statement. |
| Progressive transformation | Move toward a final transposition, time scale and velocity percentage across successive statements. |
| Interleaving | Alternate phrases from Material and **Second**, appending any unmatched phrases. |
| Phrase reordering | Reverse, shuffle with a seed or enter a one-based order such as `3 1 2`. Each phrase must appear once. |
| Diatonic interpolation | Fill gaps within each voice using the chosen scale. The passing notes share the first note's time. Separate simultaneous voices first. |
| Selective pitch substitution | Replace an exact MIDI pitch everywhere or at its Nth occurrence. |

Interleaving and reordering use assigned phrase spans when present. Otherwise they divide each source into beat windows. They take attacks starting in each span and clip releases at the boundary. They create new phrase spans and clear obsolete higher-level groups and anchors.

### Join two melodies with Elision

Select melody A and add **Transform → Thematic development → Elision**. In the inspector, connect melody B to **Second**, choose **Join** and click **Apply settings**. The source cards keep their original notes.

For example, let A be C4–D4–E4 and B be G4–A4–B4. The vertical line below separates the two attacks at the join.

| Join | What changes | Result |
| --- | --- | --- |
| Preserve A | Only B's first pitch | C4–D4–E4 ∣ E4–A4–B4 |
| Preserve B | Only A's last pitch | C4–D4–G4 ∣ G4–A4–B4 |
| Transpose A | Shift all of A up three semitones | E♭4–F4–G4 ∣ G4–A4–B4 |
| Transpose B | Shift all of B down three semitones | C4–D4–E4 ∣ E4–F♯4–G♯4 |
| Require match | Keep both parts unchanged when the pitches already agree | Conflict here because E4 differs from G4 |
| Shared attack (default) | B's first attack replaces A's final attack | C4–D4–G4–A4–B4 |
| Timed overlap | Start B the specified number of beats before A ends | Both passages sound during the overlap |

The first five choices play B after A's full duration, retaining rests and both attacks. They compare exact MIDI pitches, including octave. Chords are paired from low to high and must have equal numbers of notes. Transposing a whole phrase also requires the same semitone shift for every chord tone. A required edit to a locked pitch or a transposition outside MIDI range reports a conflict.

## Rhythm and meter

| Technique | Behavior |
| --- | --- |
| Metric modulation | Multiply event times by new pulse length divided by old pulse length. A change from 1 to 1.5 lengthens a four-beat passage to six beats. The project tempo map stays unchanged. |
| Phase shifting | Play a repeating reference with another copy that drifts by a signed beat offset per cycle. Channel 0 in the selector picks a free MIDI channel. |
| Additive rhythm | Lengthen every Nth pulse and carry the added time into subsequent events. |
| Subtractive rhythm | Shorten every Nth pulse by less than its width. |
| Tuplet transformation | Rescale the passage to fit N notes into the time of M, with tuplet annotations. Use Fragmentation first to target a short passage. |
| Accent redistribution | Cycle a list of velocity percentages across attacks. Chord tones share the same multiplier. |
| Structural alignment | Connect **Guide**. Align to a beat or measure grid starting at its first note, match the full duration, or match corresponding attacks, phrase starts or anchors. The last three modes require equal numbers of interior landmarks. |

## Harmony and counterpoint

Chord fields accept space- or comma-separated symbols such as `C Am Dm7 G7`. Use capital roots, an optional sharp or flat, and an optional suffix from `maj m dim aug 7 maj7 m7 sus4`. The progression repeats at the selected beat interval.

| Technique | Behavior |
| --- | --- |
| Reharmonization | Keep the source and add the entered repeating chord progression on a selected channel. Choose the bottom of the octave for the roots. |
| Chord substitution | Replace a complete simultaneous pitch-class match in any inversion with a root-position target chord. Doublings are collapsed. |
| Voice-leading optimization | For each attack, find an ordered octave placement minimizing movement from the preceding voicing. Preserves pitch classes in pitch order. |
| Dissonance resolution | Divide non-chord notes into a dissonance and a resolution. Choose nearest, upward or downward motion. |
| Imitation | Layer a delayed direct, inverted or retrograde answer with adjustable transposition and time scale. |
| Melodic elaboration | Decorate sufficiently long notes with a scale neighbor and return, following the next melodic direction. |
| Harmonic reduction | Estimate the best major or minor triad per beat window by sounding duration, with a small root preference. Output roots or triads. |

These are general musical edits. Use Analyze and the specialized counterpoint or harmonization rulesets for stylistic validation.

## Expression and performance

| Technique | Behavior |
| --- | --- |
| Timing humanization | Seeded timing offsets for whole chords or individual notes. Attacks never move before zero. |
| Velocity humanization | Seeded random changes bounded by the chosen amount and MIDI velocities 1–127. |
| Swing | Move the midpoint of each beat unit. 50% is straight and approximately 66.67% gives a 2:1 division. |
| Rubato | Smoothly delay or advance the middle of each fixed-length phrase while retaining its endpoints. |
| Agogic accents | Lengthen notes on a grid without moving later attacks. Notes can overlap. |
| Phrase-sensitive dynamics | Interpolate start, peak and ending velocities within each assigned phrase or fallback window. |
| MIDI CC shaping | Replace one controller on one channel with a sampled linear curve through the entered values. |
| Sustain pedal generation | Replace CC64 on one channel with repeated pedal cycles and a final release. |
| Keyswitch generation | Insert short notes at the chosen sampler pitch before selected attacks. A trigger at zero precedes the musical note. |
| Pitch bend and vibrato shaping | Combine a signed 14-bit bend ramp with sine vibrato, replacing channel bend and returning to center at the end. |

Use a configured REAPER instrument for controllers, keyswitches and bend. The receiving instrument determines the bend range and keyswitch map. ReaForm's built-in preview does not perform those messages.

## Orchestration and distribution

| Technique | Behavior |
| --- | --- |
| Automatic voice separation and allocation | Assign notes to the nearest available non-overlapping voice by pitch. Each new voice uses the next channel. This is a greedy estimate and can misidentify crossing voices. |
| Instrument assignment | Label the part, route notes to a channel and optionally send a one-based program change. Program 0 skips the change. |
| Instrument-aware transposition | Convert between written and sounding pitches for common transposing instruments or enter a custom semitone offset. |
| Voice doubling | Copy one channel or all notes to a second channel with transposition, instrument label and velocity scaling. |
| Divisi | Distribute simultaneous notes by pitch rank across the chosen number of parts, cycling for larger chords. |
| Register optimization | Choose an octave within bounds that balances proximity to a preferred center and continuity with the preceding note in each voice. |
| Instrument redistribution | Route attacks, pitch bands or phrases to a comma-separated list of named parts on successive channels. |
| Motif distribution across structural anchors | Connect **Guide**. Place the motif at each attack, phrase start or anchor. Optionally scale each copy to the next point and transpose it to the landmark pitch. |

Channel routing applies to notes. Check existing channel-specific controllers when changing orchestration. Load instruments and configure channel routing in REAPER.

## Constraints

| Technique | Behavior |
| --- | --- |
| Pitch range enforcement | Move notes into bounds by octaves or clamp them to the boundary. |
| Pitch collection enforcement | Choose the nearest allowed pitch class. Equal distances favor the lower note. |
| Harmonic constraint enforcement | Snap each note to the nearest tone of the chord at its onset. |
| Voice-leading constraint enforcement | Impose a maximum leap in each voice. Allow either octave shifts alone or any pitch. |
| Automatic violation repair | Minimize total absolute semitone change subject to pitch range, collection, maximum melodic leap, note locks and optional chord membership. Infeasible combinations report a conflict. |
| Selective note locking and preservation | Lock or unlock note indices, an exact pitch, a MIDI channel or all notes. Indices start at 1 in onset order. |

Voice-based edits use explicit voice IDs first and otherwise group by MIDI channel. Use automatic allocation or assign IDs before applying melodic constraints to a single-channel chord passage. Locks preserve source notes in downstream note-editing cards. Removing a locked note can produce a conflict. Unlock before restructuring a passage. Locks are ReaForm metadata and do not prevent edits in REAPER.
