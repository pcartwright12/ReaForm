# Textbook v1 acceptance report

28 December 2026 · ReaForm Composition v2026.12.28.6 · Lua 5.4 and REAPER 7.86+dev1202/x64

**Verdict** — The tested cases pass against the [local twelve-section specification](textbook-v1.md). The [1989 Salzer and Schachter audit](salzer-schachter-1989.md) identifies differences in downbeat completeness, rhythmic patterns, ornament direction and supported textures. The figures here describe v1 only.

## 1. Engine isolation

The generic compiler requires a domain. The application supplies the generator provider. The graph asks that provider for input counts, recipe validation and execution. The optional location callback returns opaque data. All voice, interval, texture and cadence logic lives outside the engine.

The first suite runs before application initialization with imports of counterpoint and the built-in library blocked. It generates and evaluates a nonmusical number sequence and a twelve-tone row, serializes and recomputes the graphs, compares deterministic results and exercises a missing provider, a missing domain and budget exhaustion. No counterpoint or species dependency appeared in the core or engine source scan. Headless graph clients should load `main`, install a trusted provider at startup or pass one through `options.generators`. Documents cannot supply executable providers.

## 2. Authority and policy

The [versioned index](textbook-v1.tsv) maps all 137 catalog rows to 81 distinct IDs. Chapter zero covers the eight shared definitions and checks. The inventory script reconciles 242 unique legacy settings with their topics. Catalog membership alone earns no test credit. ReaFux remains a read-only reference outside the runtime.

The **Textbook v1** checkbox on new cantus and species cards selects the versioned interpretation. Unversioned recipes preserve the prior downbeat and three-against-one policies. In the new profile, interior second- and third-species three-part downbeats require complete triads. The first-species allowance for incomplete sonorities remains available outside those positions. Sections 5 and 7 are interpreted strictly here. Three against one applies the second-species structural approach rule. The planner must use the same profile, placement, ornament, mode, tonic and range as its partner.

## 3–4. Test cases and musical changes

Each ID has a positive and negative **local** test. These are hand-specified fragments that isolate a primary decision. A passing fragment need not make the entire surrounding exercise legal. Additional variants test pickup rests and incomplete downbeat chords. The twelve held-out faults were fixed in a file before the musical changes and run in phase 6. They use separate mutations of the common test scaffold. The tests are independent of generator output, with no outside expert review.

| Section | ID pairs | Held-out fault detected |
| --- | ---: | --- |
| Shared | 8 | Separate motion, ordering and metadata tests |
| 1. Cantus | 6 | Displaced tonic breaks the cadential step |
| 2. First, two parts | 10 | Incorrect upper entry |
| 3. First, three parts | 10 | Doubled leading tone |
| 4. Second, two parts | 5 | Dissonant downbeat |
| 5. Second, three parts | 5 | Out-of-mode subdivision |
| 6. Third, two parts | 5 | Unlicensed dissonant leap |
| 7. Third, three parts | 4 | Excessive melodic leap |
| 8. Three against one | 3 | Dissonant opening |
| 9. Fourth, two parts | 7 | Missing cadential leading tone |
| 10. Fourth, three parts | 5 | Changed reference voice |
| 11. Fifth, two parts | 6 | Unsupported strong dissonance |
| 12. Fifth, three parts | 7 | Chromatic moving note |

The initial fragment pass exposed missing coordinates. The package now supplies bar, within-bar fraction, participating ranks and pairwise motion. The workbench shows musical positions. The original seven first-species examples remain unaltered. [Earlier evidence](textbook-acceptance.md) records repeated attacks, interior unisons and cadence differences. The fourth-species oracle still agrees on all 64 frozen placements.

## 5. Feasibility and reliability

An independent three-bar C-major enumerator compared 72 cases with four combinations of pruning and memoization. All **288 complete set comparisons** agreed, including 32 empty cases and 168 solutions counted across cases. The cases vary rank assignment, lower bound, leading-tone doubling policy and leap recovery severity. This establishes bounded agreement. Three bars provide limited history for testing long prefix collisions.

For the ten-bar demonstration, the independent checker works with a superset of legal paths. It tracks reachable chords, register order, motion, structural arrivals, allowed dissonance transitions and cadence requirements. It omits some longer-history rules. Empty frontiers rule out solutions in the tested domain. Surviving paths require a generated witness and evaluation. The following table reports **the first bar with no remaining independent path** for every failed fixed case. A check mark means a generated and re-evaluated witness passed independent structural checks.

| Cantus / moving | 1:1 | 2:1 | 3:1 | 4:1 | Tied | Florid |
| --- | --- | --- | --- | --- | --- | --- |
| 1 / 2 | ✓ | 7 | ✓ | ✓ | 6 | ✓ |
| 1 / 3 | ✓ | ✓ | ✓ | ✓ | 9 | ✓ |
| 2 / 1 | ✓ | ✓ | ✓ | ✓ | 5 | ✓ |
| 2 / 3 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| 3 / 1 | 10 | 9 | 10 | 10 | 5 | 9 |
| 3 / 2 | 10 | 9 | ✓ | 9 | 10 | 10 |

The seed-3 melody with MIDI range 41–79 passed 21/36 in Textbook v1. The original 24/36 profile had exactly the same failed cells except 1/2 at 2:1, 3/2 at 2:1 and 3/2 at 4:1. Those three additional failures follow from requiring full interior downbeats. The checker also eliminated all twelve original failures with that requirement removed. No timeout was counted as infeasibility. The result applies to the given rhythms, pitch range and rule interpretation.

### Planned studies

For a reproducible 36-cell C-major study, select **Plan for three voices**, seed 1, MIDI tonic 60, **Combined lowest pitch** 31 and **Combined highest pitch** 89. Generate a new reference for each placement. Match the limits, profile and texture on Combined species and use seed 1. This widened range is explicit. The original reference and default limits stay unchanged.

| Mode / tonic / starting seed | Range | Successes | Different references | Alternate lines |
| --- | --- | ---: | ---: | ---: |
| C major 60 / 1 | 41–79 | 35/36 | 5 | 0 |
| C major 60 / 4 | 41–79 | 35/36 | 5 | 0 |
| F major 65 / 2 | 46–84 | 35/36 | 5 | 0 |
| D minor 62 / 1 | 43–81 | 35/36 | 5 | 2 |
| C Dorian 60 / 3 | 41–79 | 35/36 | 6 | 2 |
| C major 60 / 1 | 31–89 | 36/36 | 3 | 0 |
| D minor 62 / 1 | 33–91 | 36/36 | 3 | 0 |
| C Dorian 60 / 3 | 31–89 | 36/36 | 2 | 0 |

Alternate lines are results outside the original sixteen first-choice cantus melodies. The largest measured final search visited 750 candidates at C major seed 1, 1/3 at 4:1. The 40,000 budget counts forward candidates per search, excluding backward preparation. The extended script prints CPU times, re-evaluates the planned cantus and its partner, and runs independent structural checks in all three tested modes.

### Resolution of the nine default-range failures

The five default-range batches originally succeeded in 171 of 180 trials. They now succeed in **175 of 180**. All five remaining cases have an empty cadence domain. None exhausted the planner. The fixed melody and all three wider-range batches retain their earlier results.

| Original failures | Cause | Current outcome |
| --- | --- | --- |
| C Dorian, seed 3, 1/2 at 2:1 and 3/1 tied | The original planner abandoned each seed at the first complete cantus without a partner. | Both generate with the original descending approach after backtracking. |
| D minor, seed 1, 1/2 and 1/3 at 2:1 | With the cantus descending, neither placement permits two distinct legal attacks over the penultimate bass. | Both generate with the permitted leading-tone approach. Locking the descending approach reports infeasibility. |
| All five batches, 3/1 at 2:1 | Top cantus, moving bass and sustained middle part leave no valid ending within 19 semitones of the tonic on either side. | Explicit cadence failure for both directions, independent of seed or preceding melody. |

**Proof scope.** The [independent enumerator](../reaform/tests/support/cadence_oracle.lua) uses tonic-relative pitches and builds triads from roots and thirds. It enumerates the two penultimate attacks and the final chord. The middle support stays fixed for 3/1. The two attacks must differ. The checker omits some historical restrictions, so its candidates form a superset. Zero candidates prove impossibility under the tested Textbook v1 rules. A nonempty set alone cannot certify a whole study.

For 3/1 with a descending cantus, two possible endings per mode survive the register, melodic and leading-tone tests. Each approaches an outer perfect by similar motion from either the accented or the intervening bass. The required check at both positions eliminates both endings. With an ascending cantus, no pair of legal bass attacks survives. Changing an earlier bar cannot affect these facts. The five trials represent three modes, two major keys and repeated C-major seeds.

The package checks the final two bars before searching a new 2:1 study. **Choose cadence direction automatically** prefers the descending close. It tries the ascending one when the descending ending is impossible. An explicit direction stays fixed. The planner tries each original first choice before resuming any suspended traversal, with at most 12 complete lines per seed. No supplied reference, pitch limit or musical rule is changed.

The 32-seed ten-family batch passed 306/320 without budget exhaustion. The 14 failures were unplanned upper fourth species. The separately planned fourth-species batch passed 192/192 across three modes and two placements.

### Minimum range adjustments

**Scope correction** — The five minima below hold under Textbook v1. The [1989 profile reassessment](edition-1989.md#five-range-cases) found zero expansion with automatic or descending closes and five semitones below with locked ascending closes. See the [original audit](salzer-schachter-1989.md) for the qualification on p. 55.

With a fixed cantus, advice covers first through fifth species and three against one, above or below. Combined species covers all six assignments of the cantus, moving voice and supporting voice across 1:1, 2:1, 3:1, 4:1, tied and florid textures. The [placement check](../scripts/check_range_advice.lua) tests 48 failures, reads the suggested edits from the inspector messages and regenerates and evaluates each study on a copy.

The search counts every semitone added below or above the current range, up to 12 in total. It tries one limit first on ties. For example, a middle cantus with the moving voice on top at 1:1 needed MIDI 47–69 from 49–67. The [split-range test](../reaform/tests/test_species_advice.lua) rules out all ten smaller possibilities, including the original range.

ReaForm displays advice only after it rules out smaller expansions and generates and evaluates a complete study. A search limit or unresolved smaller range leaves the minimum unknown. For a new fourth-species or combined plan, an impossible cadence triggers the check. ReaForm verifies both the new cantus and its partner study using partner seed 1. To accept an adjustment manually, edit the indicated **Partner** or **Combined** limits and match them on the species card. With a fixed reference, edit **Lowest pitch** or **Highest pitch** on the species card itself. Trials never update the recipe, replace the reference or publish a take.

#### Original five default-range cases

For the five remaining trials, **lower the minimum by five semitones and leave the maximum unchanged**. Each has the cantus on top, moving bass and 2:1 texture. Automatic direction uses a leading-tone approach at this minimum. With the descending direction locked, the minimum expansion is six semitones. These additional trials leave the default-range results above unchanged.

| Mode | Starting seed | Original MIDI limits | Automatic or ascending | Locked descending |
| --- | ---: | --- | --- | --- |
| C major | 1 | 41–79 | 36–79 | 35–79 |
| C major | 4 | 41–79 | 36–79 | 35–79 |
| F major | 2 | 46–84 | 41–84 | 40–84 |
| D minor | 1 | 43–81 | 38–81 | 37–81 |
| C Dorian | 3 | 41–79 | 36–79 | 35–79 |

The [regression suite](../reaform/tests/test_range_advice.lua) defines expansion as total semitones added across both bounds. The independent cadence checker examined 245 combinations across the five recipes and both directions, including all splits up to each successful expansion. Every smaller expansion failed the necessary cadence conditions. Each minimum produced a complete, re-evaluated study whose bass actually reached the proposed limit. The top cantus already fits under the original ceiling, so moving that ceiling cannot create more room below it.

## 6. Native and release checks

The full suite passed **823 tests**. The [native report](../output/musical-acceptance.txt) records ten original minimum-range checks and seven additional range checks, nine default-range regressions, 107 musicianship checks, 12 held-out findings, 36 wide-range planned graph replays, both fourth-species placements, and a workbench document export and reload. The held-out API and persisted recipe checks compare verdict, score and diagnostics. Per-run context and result IDs differ by design. The graph checks rerun serialized recipes and compare event data with the direct API. REAPER's project and transport counters were unchanged during the test. The playback checks used zero preview gain.

[Fourth-species review](../output/parity-4.wav) and [florid review](../output/parity-5.wav) play the moving voice alone and then in context. Measured all 10 and 27 solo frequencies respectively within 0.53 cents, with silent separation and no clipping. The fourth-species middle line has a conspicuous descending octave before its first suspension and a later ascending sixth. The florid upper line returns to the suspended note before completing its resolution. These observations come from notes and waveform measurements. A [subsequent listening review](chapter-10-listening.md#comparison-listening) examined both exports by ear.

### Remaining verification

Review prolonged-counterpoint exceptions, alternative cadences, the strict reading of full downbeats, additional modes, longer histories and the quality of wide-register solutions against an identified edition and independent annotations. ScoreWright accepts a signature and MIDI numbers. Exact engraved accidentals remain unverified. The inspector retains the written pitch. Full external textbook certification is deferred.

### Reproduction

Run from the repository root with Lua 5.4. The last command writes the review WAVs. Run `scripts/reaper_acceptance.lua` as a ReaScript in a separate blank project for the native report.

```text
lua reaform/tests/runner.lua --stackedit
lua scripts/check_textbook_inventory.lua
lua scripts/check_search_parity.lua
lua scripts/check_range_advice.lua
lua scripts/diagnose_three.lua legacy
lua scripts/diagnose_three.lua
lua scripts/check_parity_matrix.lua extended
lua scripts/check_generation.lua 32 failures textbook_v1
lua scripts/check_fourth_planning.lua 32
lua scripts/render_parity.lua
```
