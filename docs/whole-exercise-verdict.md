# Whole-exercise review · 1989 edition · 2026-12-28

**Verdict.** The six phases below passed their recorded checks. ReaForm has working exercises and analytical tools across all ten chapters. Full equivalence to Salzer and Schachter remains unverified. No second reader adjudicated these scores. The original [source audit](salzer-schachter-1989.md) identifies the edition and page conventions.

## 1. Complete exercises and annotations

[Ten complete studies and ten changes](../reaform/tests/test_whole.lua) are stored independently of the production generator. The first five were written for this review and revised after draft failures, including parallel perfects and an incorrect cadential approach. The other five use [frozen original ReaForm scores](../reaform/tests/support/whole_scores.lua) from earlier reviews. Chapter 6 uses the plain structural line from Chapter 7. Each study is evaluated in full. The expectation identifies one decisive violation and its one-based position. Other diagnostics can coexist.

| Chapter | First change | Expected rule and position | Second challenge position |
| --- | --- | --- | --- |
| 1 | Fourth over G inside first species | FS2-VERT 5 | 3 |
| 2 | Accented second over F | SS2-VERT 7 | 9 |
| 3 | Accented second over F | TS2-DIS 13 | 9 |
| 4 | Leap out of the prepared seventh | FO2-SUS 2 | 6 |
| 5 | Replace the cadential leading note | FO2-CAD 13 | 7 |
| 6 | Replace a structural soprano pitch | prolonged.structure 3 | 10 |
| 7 | Substitute a leap for a neighbor | prolonged.surface 2 | 5 |
| 8 | Change the final soprano note | chorale.melody 10 | 3 |
| 9 | Raise the modal bass before the final | combined.cadence 18 | 5 |
| 10 | Change the second ground statement | history.design 9 | 17 |

[Secondary checks](../scripts/whole_oracle.lua) inspect the actual notes without calling generation or production rule predicates. They check selected consonances, dissonance handling, reference fidelity, structural anchors, ground and return relationships. All ten bases passed and all ten changes failed. The script separately checks 45 recorded Phrygian closes, including register-specific contrary motion. It cannot establish that every other musical decision was correct. The [release challenges](../reaform/tests/test_whole_release.lua) are ten fresh edits on these same scores. Direct and serialized evaluation agreed on every diagnostic. These edits are held out from development, while the underlying scores are shared.

## 2. Species and paired textures

Use the 1989 profile. The optional second break in fourth species uses `second_break` after `break_bar` (p. 86). The optional second crossing uses `second_cross` after `cross_bar` for middle third species (p. 71). ReaForm requires an intervening ordinary bar as a conservative exercise design. In non-imitative 5+5 the new `pair_rhythm="exchange"` alternates halves against quarters (pp. 351–52). Match options on planning and realization cards. [Tests](../reaform/tests/test_spans.lua) cover D with twelve notes, C with two changes in the sounding bass, F with exchanged speeds and rejection of consecutive breaks.

The [new fixed-input audit](../output/whole-review/replay.tsv) matches the [prior 180 rows](../output/pair-proof.tsv), including states, trials, positions and cantus pitches. The old inputs still give 79 successes. [Opt-in alternatives](chapter-9-options.md) cover the other 101. The separate Phrygian check verifies the chosen interpretation of pp. 10, 33 and 403. Further historical cadences, exceptional ornaments and the full combination space of imitations, ties and crossings remain open.

## 3. Prolongation and alternative readings

Use `nested` in Elaboration by span. An outer neighbor is itself decorated and returns before the structural arrival. **Infer with later figures first** changes priority when candidate reductions overlap. The existing inference remains available. Each action creates a separate take. The two readings can converge.

For analytical work, pass `retain_times={2,5}` to the reduction module to protect selected attack times in beats. It also returns a framework from those points and the endpoints. [One ambiguous exercise](../reaform/tests/test_readings.lua) has no surface parallel but has parallel fifths between selected points 2 and 5. The choice of structural pillars is a musical hypothesis. Neither a reduction nor a disappearing parallel overrides the elementary checks. Full long-range analysis and stylistic exceptions require further judgment (pp. 144, 177–89, 222).

## 4. Chorales

On Harmonize soprano use comma-separated note numbers starting at 1. Set phrase keys first. **Pivot notes in new keys** (`pivots`) selects a common stable triad within a phrase, retaining the previous key up to that point. The initial key is home. **V/V at notes** (`applied`) requests a secondary dominant or seventh followed by V. **Continue previous harmony at notes** (`sustain`) keeps the chord across a soprano change and permits revoicing. These options favor independent inner movement. Existing plans use the original scoring.

The [18-note case](../reaform/tests/test_pivots.lua) moves from C into G and back at 4 and 12, continues the opening harmony at 2 and tonicizes G at 15. The previous four-phrase, 30-note study still passes. This covers selected techniques from Chapter 8. It permits one stable pivot per phrase and does not cover arbitrary chromatic modulation or every chorale idiom.

## 5. Historical integration and listening

Use **Integrated historical study** and design `variations` in major. Six statements of a descending ground combine turns in different voices, prepared 4–3 delays, extended phrase endings and a plain return. The generated study lasts 53 beats. [Tests](../reaform/tests/test_variations.lua) verify recurrence, both active upper voices, the four resolutions and rejection of a changed release. This is an original design drawing on Chapter 10 techniques. The fixed ground leaves limited variation between seeds.

| Review | Audio | Engraving | Listening observation |
| --- | --- | --- | --- |
| Variations, seed 4 | [Listen](../output/whole-review/Ground1.wav) | [PDF](../output/whole-review/Ground1.pdf) | The middle turns stand out after the first suspended passage. The recurring bass is easy to follow. |
| Variations, seed 15 | [Listen](../output/whole-review/Ground2.wav) | [PDF](../output/whole-review/Ground2.pdf) | Very similar contour. No strong preference between the two. The return is clear but the pulse is quite regular. |
| Chorale, flowing | [Listen](../output/whole-review/Chorale1.wav) | [PDF](../output/whole-review/Chorale1.pdf) | The lower voices carry motion through the phrase and give the last cadence more momentum. |
| Chorale, plain | [Listen](../output/whole-review/Chorale2.wav) | [PDF](../output/whole-review/Chorale2.pdf) | Chord changes are easier to isolate. Both settings need more space between phrases. The seed and figuration both differ. |
| Nested motion | [Listen](../output/whole-review/Nested.wav) | [PDF](../output/whole-review/Nested.pdf) | The opening turn is distinct against a stable lower pair. The held middle span sounds comparatively static. |
| Interrupted fourth | [Listen](../output/whole-review/Breaks.wav) | [PDF](../output/whole-review/Breaks.pdf) | The upper part briefly catches the pulse twice, then leans across the bar again. |

The assessment used the rendered instrumental WAVs, with mono listening copies. The separate [SWS log](../output/whole-review/playback.txt) verifies the same six files played through REAPER at gain 0.15. This was not a blind panel or a recording of device output.

## 6. Release evidence

- 1,045 tests passed, including 13 engine isolation checks. No changes to the engine or core were required. Existing documents were not migrated.
- [REAPER 7.86 acceptance](../output/whole-review/acceptance.txt) created and evaluated the 177-event study through the workbench presenter and passed 57 focused checks. The initial combined run stalled during deferred workbench testing. Closing the disposable workbench before the batch checks succeeded. An audio timeout cleared when playback ran in its own instance. Both successful runs retained zero tracks, zero items, project change counter 2 and stopped transport. The original stall was not diagnosed.
- [Written notes](../output/whole-review/written.tsv) were engraved via MusicXML and MuseScore 4 after LilyPond failed. All 564 spelled notes matched the re-exported MusicXML, including octave and alteration. MIDI track order, note counts, pitches and onsets matched. The duration test allows playback articulation within 15 percent or 0.12 units of an eight-unit source beat, whichever is greater. The D score was visually checked for a two-sharp signature, rest and broken ties at bars 4 and 7. ScoreWright's in-app spelling remains unverified.

### Reproduction

With the existing audit inputs and output/whole-review directory, run from the repository root. The rendering scripts use the local Windows GM bank, NumPy, mido and MuseScore 4.

```
lua reaform/tests/runner.lua --stackedit
lua scripts/whole_oracle.lua
lua scripts/audit_pairs.lua --review
lua scripts/whole_listening.lua
py -3.13 scripts/render_ensemble.py --whole
py -3.13 scripts/whole_notation.py
```

Run scripts/reaper_whole.lua and scripts/reaper_whole_play.lua separately in fresh blank REAPER instances. The latter uses SWS. Keep the previous audition and recipe archives for comparison.
