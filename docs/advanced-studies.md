# Advanced studies in ReaForm

Select a single contiguous melody in **Composition** and choose one of the three new cards under **Generate**. For a first run, use a C major **Cantus firmus** at seed 3. Match the mode and tonic on the new card. **Show written pitches and figures** displays annotations. **Evaluate current take** checks the actual notes against the recipe. **Keep independent take** saves a separate copy.

The new cards use the 1989 Salzer and Schachter edition. The old **SATB chorale** card still uses its chord list. Existing exercise profiles, source material and stored outputs require no migration. The older standalone presenter uses a generated seed-3 example when there is no graph input.

## 1. Imitative counterpoint

The book distinguishes exact answers from changes required by the key on p. 353 and develops independent points of imitation on pp. 380–394.

- **Imitative counterpoint** takes the first 2–16 notes of the selected line as the subject. The line supplies the subject only. It need not continue as a cantus. Set the delay in subject attacks, including their original durations. A shorter delay permits overlapping entrances.
- List two to four distinct entry registers as signed diatonic steps from the subject, beginning at zero. For example, `0,7,14` introduces successive octaves. `0,-7` answers below. MIDI channels follow sounding rank, while the list determines entrance order.
- **Strict** preserves semitone distances. **Diatonic** preserves scale-step distances. **Inversion** reverses the diatonic contour. **Tonal** adjusts degree five toward tonic for an answer at the fifth above or fourth below. Try `0,4`. **Augmentation** doubles the answer durations and **diminution** halves them.
- After each statement, the free parts move against the remaining entries. The solver checks consonant support, spacing by rank and perfect parallels and closes with a dominant-to-tonic bass. An incompatible subject or interval plan can fail. A strict answer is never silently rewritten as a tonal one.
- On **Combined species**, choose the edition profile, **Two moving voices**, `5+5`, **Imitate after one bar** and **Extend imitation**. Choose an answer type and number of bars. The existing one-bar answer remains available with the extension off. Match these settings on a planned cantus. Try the fixed seed-3 reference with ranks 2 and 3 and two bars of diatonic imitation.

## 2. Prolonged counterpoint

The **Prolonged counterpoint** card treats the source as structural soprano tones. It chooses a three-part framework, tests structural voice leading, then checks the foreground including preparation and resolution. Chapters 6–7 discuss chord prolongation, unfolding, dissonance, repetition, harmonic organization and chromaticism (pp. 144, 153, 177–178, 189–190, 200, 210 and 222).

Use `auto` for a mixture or a comma-separated cycle of choices, one per source tone. The final tone stays plain. The source must fit the mode and support a tonic bass at the close.

| Choice | Treatment |
| --- | --- |
| `plain` | Structural chord alone |
| `neighbor`, `chromatic` | Diatonic or chromatic displacement and return |
| `passing` | Stepwise connection between structural tones a diatonic third apart |
| `unfold` | Move to another register of a chord member and return |
| `alternation` | Exchange fifth and sixth over a stationary bass |
| `dominant` | Interpolate a local dominant within tonic support and resolve its leading tone |
| `suspension` | Tie a prepared inner pitch into the next span and resolve it down |

Try `plain,plain,suspension,plain,plain,plain,plain,plain,plain` on the demonstration line. **Keep structural reduction** extracts the sustained framework from the current take as a new source. It uses the saved recipe and connected melody. The reduction is also available as `R.load_ruleset("prolonged").reduce(options, material)` with `options.reference` set to the source.

## 3. Harmonize soprano

The Chapter 8 workflow moves from single phrases (p. 273) through groups (p. 293) to whole settings (p. 305). **Harmonize soprano** preserves the supplied tune, including repeated attacks and unequal lengths, and generates bass, tenor and alto jointly. It accepts major or minor. The working MIDI ranges are 36–60, 45–67, 50–74 and 57–81 from bass to soprano. Out-of-range melodies remain unchanged.

1. Enter phrase ends as one-based note numbers. ReaForm adds the last note automatically. Leave the box empty to read `fermata=true` markers or use a single phrase. Each phrase needs at least three notes.
2. Enter cadences in order. Use `auto`, `authentic`, `half`, `plagal`, `deceptive`, `dominant`, `relative` or `picardy`. The latter three allow local goals or a major ending in minor. Try end `4` and `half,authentic` on the demonstration line.
3. Choose `plain`, `suspensions` or `flow`. The last adds passing motion where the lower voices permit it. The solver considers complete triads, inversions, dominant sevenths, characteristic omissions, spacing, doublings, parallels and tendency-tone resolution. It plans phrase endings together and retains voice leading across boundaries.

The soprano events carry harmony and cadence labels. Fermatas mark phrase goals without lengthening the source. No project MIDI is written by these operations.

## Scope and checks

These are bounded composition exercises. The answer types implement specific transformations, the reduction assumes the supplied framework, and the chorale planner uses a tonal chord vocabulary with designated local cadences. Arbitrary score analysis, unconstrained modulation, stylistic imitation of a particular composer and exhaustive certification of the book are outside the tested scope.

[Advanced tests](../reaform/tests/test_advanced_studies.lua) compare generated and reloaded graphs, inspect voice entries, reject altered answers and broken ties, recover structural tones and verify soprano and phrase preservation. [Workbench tests](../reaform/tests/test_graph_workbench.lua) exercise all three cards and independent reduction. Run `lua reaform/tests/runner.lua --stackedit` to repeat them. The [native report](../output/musical-acceptance.txt) includes the advanced checks in REAPER. Hear the [imitative entries, reduction, foreground and chorale](chapter-10-listening.md#comparison-listening) side by side.
