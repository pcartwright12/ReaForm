# Salzer and Schachter · Six-phase acceptance report

**Verdict** — All ten chapters have exercises or analysis support. Full textbook equivalence remains unverified. The 1989 Morningside edition is the authority for this review. Keep the [original audit](salzer-schachter-1989.md) and [edition guide](edition-1989.md) alongside these results. New options are off by default.

## 1. Independent decisions

[25 local cases](../reaform/tests/test_edition_decisions.lua) use written expectations for perfect parallels, upper and lower suspension releases, short-note motion and chord completeness. All agreed with the selected predicates. These local decisions cannot establish the accuracy of a whole-score evaluator. The annotations are original exercises, without independent second-reader adjudication.

## 2. Two moving voices and imitation

Choose **Check passing motion on quarter three** for 2+3 in the edition profile. The option checks approach and continuation on a dissonant third quarter above a stable second-species note and allows stepwise interaction between the moving voices. Match this option on a planned cantus. For staggered imitation choose **Set individual delays**, enter `4,2` for three entries and select **Add free continuation** with four beats. Delays count original subject attacks from the preceding entry.

The [Chapter 9 follow-up](chapter-9-feasibility.md) supersedes the original counts below. Four studies were recovered. The other 101 have empty solution sets under the fixed inputs. No timeouts remain.

[Original fixed-reference sweep](../output/pair-matrix.tsv) — seed 3 cantus per mode, partner seed 1, six assignments, six modes, default rhythmic patterns and limits. Each successful take passed evaluation. The earlier 180 successful plans concerned one moving line and a newly planned reference. This sweep holds the reference fixed and uses two moving parts.

| Pair | Evaluated successfully | Search returned no solution | Budget exhausted |
| --- | ---: | ---: | ---: |
| 2+2 | 18 | 16 | 2 |
| 2+3 | 28 | 7 | 1 |
| 2+4 | 7 | 23 | 6 |
| 3+4 | 5 | 21 | 10 |
| 5+5 | 17 | 10 | 9 |
| Total | 75 | 77 | 28 |

The original counts alone could not establish impossibility. The matrix does not exhaust pickups, tie breaks, imitative transformations or all seed choices.

## 3. Structural analysis

**Infer reduction from notes** on a prolonged study reads three contiguous, simultaneous lines. The original **Keep structural reduction** still uses the saved framework. Lua callers can run `require("reaform.rulesets.counterpoint.reduction")(material, options)` without a recipe. Inspect `surface` and each entry in `levels` for perfect parallels, removed figures and playable material. Compare the same voice pair at each level. A disappearing surface parallel requires contextual judgment.

The inference uses successive local reductions for passing notes, diatonic and chromatic neighbors, tied suspensions, unfolding and returning voice exchanges. It preserves endpoints. A reduction is a hypothesis. Repeated chords may be structural, and alternative hearings and long-range dependencies need human review. [Nine checks](../reaform/tests/test_inferred.lua) include nested reductions and a deliberately retained parallel.

## 4. Chorales

**Plan phrase keys** accepts one region per phrase, ending at home. Choices are home, dominant, subdominant and relative. Each region receives its own triads, dominant seventh, spelling, local scale for passing tones and cadence plan. Voice-leading checks continue across phrase boundaries. [The 30-note test](../reaform/tests/test_regions.lua) uses ends `7,14,21`, keys `home,dominant,subdominant,home` and four authentic cadences. It checks soprano fidelity, all four goals and both F sharp and B flat. Mid-phrase pivot selection and arbitrary chromatic modulation remain outside this model.

## 5. Integrated history

Choose **Integrated historical study** on Historical voice leading. The designs combine techniques from Chapter 10 over four spans. **entries** combines imitation at the octave with recurring contours and free bass choices. **ground** uses recurring bass, unfolded upper motion and a literal return. **tenths** combines outer tenths with delayed sevenths resolving to sixths and chromatic inflections. [Major and minor replay tests](../reaform/tests/test_cycles.lua) inspect relationships and reject changed endings. These designs constrain each phrase and share the line and motion preferences. They do not model every historical idiom or judge arbitrary repertory.

## 6. Listening and regression

The [REAPER action](../scripts/reaper_edition.lua) plays the 12 full mixes at preview gain 0.15. I listened to mono folds of the balanced instrumental source WAVs in randomized seed order within each pair. I knew the exercise type and recorded preferences before reading the [seed key](../output/edition-listening/key.tsv). This is a single-listener comparison. All twelve files differ, with no clipping.

| Study | Listen | Finding |
| --- | --- | --- |
| Entries | [A](../output/edition-listening/1A.wav) · [B](../output/edition-listening/1B.wav) | Slight preference for A. The second ascent stands out and the lower part moves more clearly through the return. Both have a square pulse. |
| Ground | [A](../output/edition-listening/2A.wav) · [B](../output/edition-listening/2B.wav) | A. More space between the upper attacks on the first cycle. The ostinato is easy to hear but both versions repeat insistently. |
| Tenths | [A](../output/edition-listening/3A.wav) · [B](../output/edition-listening/3B.wav) | Tie. The third span is the high point. Small changes in the inner turns make little difference to the whole descent. |
| Imitation | [A](../output/edition-listening/4A.wav) · [B](../output/edition-listening/4B.wav) | A. The descending continuation gives the close more weight. B stays bright and high. |
| Chorale | [A](../output/edition-listening/5A.wav) · [B](../output/edition-listening/5B.wav) | B. The tenor moves earlier and the final phrase has more lift. Neither version gives much space to breathe between phrases. |
| Prolongation | [A](../output/edition-listening/6A.wav) · [B](../output/edition-listening/6B.wav) | B. The upper ornament and the inner response separate more easily. Both are short and share the same closing dip. |

The [playback log](../output/edition-listening/playback.txt) records progress and project counters. The full suite passed 963 tests including 13 isolation checks. Run `lua reaform/tests/runner.lua --stackedit`, then `lua scripts/check_pair_matrix.lua`. To replace the current listening set, run `lua scripts/edition_listening.lua`, `py -3.13 scripts/render_ensemble.py --edition` and the REAPER action with SWS installed. Rerandomizing changes the A/B assignments, so retain the key and WAVs alongside these notes.
