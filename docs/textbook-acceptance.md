# Musical acceptance, 28 December 2026

This document describes the unversioned baseline. The [Textbook v1 report](textbook-verdict.md) covers the new profile, current native acceptance and fixed versus planned results.

## REAPER

[Native run log](../output/musical-acceptance.txt) · [First species duet](../output/acceptance-counterpoint.wav) · [Fourth species duet](../output/acceptance-species_4.wav) · [SATB](../output/acceptance-chorale.wav)

REAPER 7.86+dev1202 x64 ran ReaForm v2026.12.28.1 in an isolated graph with no linked project or autosave. All ten generators produced ready material, passed evaluation and ran in the real workbench. The run also generated a lower fourth-species partner in minor and rerolled its cantus. SWS progressed through both five-second duets and the two-second chorale. Preview gain was zero. Listening used copies of the synthesized WAVs. The delayed entry and sustained notes in fourth species are distinct from the simultaneous attacks in first species. The single synth tone blends voices at close intervals. Track FX, instrument playback and live MIDI publication were outside this test.

A startup run detected a state change. The instrumented rerun measured the blank project's counter advancing from 1 to 2 before ReaForm opened. From creation through playback the counter remained 2, track and item counts remained zero and transport was stopped. A prior ReaForm v2026.12.27.10 instance displayed a ReaImGui Missing EndChild error. That older session was left alone. The fresh instance closed after testing.

## Why all seven ReaFux lines failed

ReaFux src/species/first_species.lua creates separate Note.new events. They have tied=false. The capture checks that fact. Its validator treats repeated_pitch and vertical.unison_usage as warnings by default. Its no-hard-errors test therefore does not certify the prohibitions in sections 2 and 9 of tests/TEXTBOOK_RULES_SOURCE_OF_TRUTH.md. Both engines evaluated the same pitches. The extracted fixtures retain every attack.

| Seed | Repeated attacks at bars | Medial unison | Last two counterpoint pitches |
| --- | --- | --- | --- |
| 1 | 2 | 4 | F4 → C5 |
| 2 | 2 | 6 | A4 → C5 |
| 3 | 5, 7 | 3, 5 | A4 → C5 |
| 4 | 3, 6 | none | B4 → C5 |
| 6 | 2, 4 | 4 | F4 → C5 |
| 7 | 2, 4, 7 | 4 | A4 → C5 |
| 8 | 2, 4 | 4 | A4 → C5 |

The cantus ends D4 → C4 in each case. Six partners omit B at the penultimate bar. Seed 3 also opens at unison above and has register and motion problems. Seed 4 passes when the two repeated pairs are explicitly merged into two-bar holds. ReaForm never rewrites attacks as ties during evaluation. Original results remain 0/7 under textbook checks. All seven legacy cantus lines now pass. Seed 5 produced no legacy cantus. In reverse, ReaFux accepted all eight new cantus and eight new first-species lines. Holding a note across two slots is now preserved in the comparison.

## Why fourth species fails

Each weak attack must be consonant, survive a change of support, and leave a legal next attack. The penultimate attack must be a leading tone. A prefix can be valid while the required leading tone is unreachable without an unprepared dissonance, illegal leap, or parallel perfect. Reordering candidates cannot create such a path.

On the original 32 fixed cantus lines the old solver succeeded 12 times above and 7 below, with 15 distinct solvable references. Removing the old cadence check alone yielded 29 above, removing its melodic interval check yielded 30, and removing the suspension predicate yielded 32. These were diagnosis runs only.

The revised rules allow textbook sixths and octaves and reverse direction after large leaps. A weak entry has a perfect-consonance preference. Suspensions are now classified by voice placement and interval transition. The final strict results on the same fixed inputs were 14 above and 6 below, with 16 distinct solvable references. Independent exhaustive enumeration agreed on all 64 placements. Of 18 upper failures, 17 admitted eight-bar prefixes but no valid close. Disabling structural parallel checks would raise the upper count to 29. Those checks remain active.

For a new exercise, select **Cantus firmus → Plan for fourth species**. Choose lower placement if desired, generate, then attach **Fourth species** with matching placement, mode and tonic. The planner tries up to 16 deterministic starting points with up to 12 completed candidate probes each. It never edits an existing reference. All 192 planned trials passed across major, minor and Dorian, both placements and seeds 1–32. These tests measure creation of compatible pairs, not arbitrary melody harmonization.

## Scope and reproduction

The expanded placement test used seeds 1–128 in each mode and position. All 768 planned exercises generated and passed evaluation. The number of distinct cantus lines was 102 above and 84 below in major, 104 and 87 in minor, and 105 and 94 in Dorian. Different seeds can converge on the same reference. These counts do not establish feasibility in other modes, registers, lengths or grids.

The three-part stress test held the demonstration cantus fixed at seed 3. Voice ranks are numbered from the bass up. A dash means this solver found no solution within its candidate vocabulary. The fixed melody passed 24 of 36 tests. Backward filtering eliminated the five previous budget failures. All 12 remaining failures exhausted the available choices.

| Cantus / moving rank | 1:1 | 2:1 | 3:1 | 4:1 | Tied | Florid |
| --- | --- | --- | --- | --- | --- | --- |
| 1 / 2 | Pass | Pass | Pass | Pass | — | Pass |
| 1 / 3 | Pass | Pass | Pass | Pass | — | Pass |
| 2 / 1 | Pass | Pass | Pass | Pass | — | Pass |
| 2 / 3 | Pass | Pass | Pass | Pass | Pass | Pass |
| 3 / 1 | — | — | — | — | — | — |
| 3 / 2 | — | Pass | Pass | Pass | — | — |

The standard unplanned 32-seed batch produced 306/320 successes. Fourth species reached 18/32 above. All nine other families reached 32/32. No budget exhaustion occurred in that batch. The frozen baseline and the new generated references are different populations.

## Writing a study

**Three voices.** On a new cantus, choose **Plan for three voices**. Assign two different ranks from 1 (bass) to 3 (top). The remaining voice supplies whole-note support. Choose a ratio of 1, 2, 3 or 4, or select texture 4 for syncopation or 5 for florid writing. Generate, then add a Combined species card with matching settings and seed 1. Planning tries up to 16 consecutive cantus seeds with the standard combined rules and range. An existing reference stays fixed. All 36 planned placements and textures passed in C major starting at seed 1. Separate reference coverage found a solution in seeds 1–8 for every cell.

The search works backward from the cadence and checks longer histories going forward. It compares the sounding voices at every change and the structural voices on downbeats. Held notes keep their pitch. The rules check overlap, parallel and hidden perfects, runs of four like intervals in any pair, incomplete chords, leading-tone doubling and the resolution of a suspended voice against both supports. Bass doubling is a preference. Large leaps without recovery produce a warning.

**Ornaments.** Choose `cambiata` or `double_neighbor` and a one-based bar in third species or florid writing, including their three-part versions. The default `auto` recognizes figures without requiring one. A cambiata descends by step into dissonance, skips down a third to consonance and steps up. Double neighbors surround the initial pitch and return to it. The fourth note completes the check. Three-against-one permits optional single neighbors. **Decorate the final suspension** adds an early resolution, a return to the suspended pitch and a final resolution.

**Florid rhythm.** Enter `flow` for seeded variation, leave blank for the original cycle, or enter a comma-separated cycle such as `tie, turn, running, short_long`. Other choices are `halves`, `quarters`, `long_short` and `eighths`. A tie uses the next half bar for its continuation. Reserve a full bar for a requested figure. The entry and final three bars have their own patterns. Repeating a body cell three times gives a warning. Review without a rhythm recipe recognizes supported cells from note durations and verifies their onsets. Arbitrary rhythms outside this vocabulary remain unsupported.

**Pitch spelling.** Set the MIDI tonic and optionally enter a matching letter name such as `C#` or `Db`. Automatic spelling minimizes the number of key accidentals across major, minor, Dorian, Phrygian, Lydian and Mixolydian. **Show written pitches and figures** lists beat, voice, scientific pitch and detected figure. Generated notes carry `spelling` and materials carry `key_signature`. The `pitch.spelling` rule checks supplied names, octave boundaries and altered melodic intervals. MIDI-only notes use the selected key. ScoreWright receives the key signature and numeric notes. Its current API controls individual engraved accidentals. MIDI alone cannot preserve a distinction such as B#3 versus C4.

The three-part matrix establishes coverage with generated references. Independent textbook verification of every placement remains open. The separate SATB prototype uses root-position triads.

Run the following from the ReaForm root. Only the comparison requires sibling ReaFux. Run scripts/reaper_acceptance.lua as a native ReaScript in a blank project for the host check.

```text
lua reaform/tests/runner.lua --stackedit
lua scripts/compare_reafux.lua 8 capture
lua scripts/fourth_diagnosis.lua
lua scripts/check_fourth_planning.lua 128
lua scripts/check_generation.lua 32
lua scripts/check_voices.lua
lua scripts/check_voices.lua coverage 32
lua scripts/check_voices.lua planned
lua scripts/check_ornaments.lua
```

The full suite passed 567 tests, including 107 musicianship checks. Spelling tests round-trip every MIDI pitch across 12 tonics and six modes. The native ReaForm v2026.12.28.3 run also exercised planned three-part counterpoint, D-flat spelling, both four-note figures and a decorated resolution. See the [REAPER report](../output/musical-acceptance.txt).
