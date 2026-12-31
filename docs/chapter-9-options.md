# Chapter 9 · Alternatives for the 101 fixed-input failures

[Filter the 101 cases and inspect proposed cantus lines](../output/pair-options.html). Download the [first pass](../output/pair-verified.tsv) and [Phrygian results](../output/pair-phrygian.tsv).

**All 180 placements now have a demonstrated solution with opt-in alternatives.** The [fixed-input audit](chapter-9-feasibility.md) still gives 79 unchanged successes. Of the 101 alternatives, 54 retain the original cantus and 47 use a new line among the settings tested. No existing recipe was migrated.

The first pass below accounts for 71 alternatives under the original cadence policy. The [Phrygian follow-up](#5-phrygian-cadences) covers the other 30.

| Pair | Reassessed | New cantus alone | Original with wider range | Original with changed rhythm | Any verified option |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2+4 | 28 | 22 | 10 | 2 | 22 |
| 3+4 | 29 | 22 | 9 | 2 | 23 |
| 2+2 | 18 | 8 | 4 | 0 | 12 |
| 2+3 | 8 | 2 | 2 | 0 | 2 |
| 5+5 | 18 | 8 | 4 | 0 | 12 |
| Total | 101 | 62 | 29 | 4 | 71 |

The middle columns overlap. The last column also includes combinations of changes. All cases use the 1989 profile, a ten-note C cantus in the indicated mode, original seed 3, partner seed 1, original partner limits 41–79, and interaction checking for 2+3. Ranks are ordered from low to high. The moving rank gets the first species listed.

## 1. Plan a new line at the original limits

Use a new **Cantus firmus** card. Choose **Salzer & Schachter (1989)**, **Plan for three voices**, automatic cadence direction and **Two moving voices**. Select the pair and ranks, then opt into **Search cantus and both lines together**. Connect it to **Combined species** with the same edition, mode, pair, ranks, limits and rhythmic options. The new search is deterministic and can take longer than the seeded planner. It is for non-imitative pairs using default hard rules. Keep the switch off for previous planning behavior.

A [preliminary seed sample](../output/pair-plans.tsv) missed valid lines. The [joint search](../output/pair-joint.tsv) instead considers the cantus pitch at each downbeat together with the partner attacks. A broad search excludes unreachable continuations. A second search keeps the full cantus prefix, tests the actual melodic constraints and tracks structural interval runs. Both the new melody and its realization are evaluated. The table shows one feasible line per successful case, without claiming a preferred musical ranking.

## 2. Retain the original cantus and change only the limits

Read the [minimum edits](../output/pair-minima.tsv) and enter the suggested endpoints manually on **Combined species**. The cost is the total number of semitones added below and above. For example, C minor 2+4 with ranks 2 and 3 needs 36–84, a split cost of ten. For C Mixolydian 2+4 with ranks 3 and 2, 19–79 is the minimum. That very low bass may be impractical. Planning a new line keeps 41–79.

The [first sweep](../output/pair-ranges.tsv) checks increasing totals through 12, including split edits. Additional endpoints that add no permitted pitch cannot improve a smaller range. For larger cases the search checks the full usable MIDI interval, then minimizes feasible edits. An outside cantus already bounds both other voices on its own side. Reachability is monotone under expansion. A separate Python enumeration checks every reported minimum against all relevant intervals one semitone cheaper, including the structural interval and incomplete chord limits. All 29 minima passed. The other 72 fixed lines cannot be rescued by range alone under the original rhythm and policies.

## 3. Retain the original cantus and limits, change the rhythm

[448 trials](../output/pair-rhythms.tsv) applied the following choices separately. Source pages refer to Salzer and Schachter, *Counterpoint in Composition*, 1989 Morningside edition. The tested combinations are applications of the rhythmic principles. They do not exhaust the chapter.

- **2+2 and 2+3** — rest on the first subdivision in one moving voice, following the opening principles on pp. 39 and 71. Use **Alternate paired rhythm** with `lead_rest` or `answer_rest`.
- **2+4 and 3+4** — interrupt syncopation once at bar 3 through 8 (p. 86 and the combinations on pp. 342–347). Set **Break ties at bar**. Preserve the existing dissonance and preparation checks.
- **5+5** — reverse which part is quicker or alternate halves against half-plus-two-quarters (pp. 351–352). Choose `reverse`, `sparse` or `mirror` without imitation. Opening and closing cells stay fixed.

Only interrupted ties worked as a single rhythmic change. C Lydian 2+4 with ranks 2 and 3 works at bar 3. C Mixolydian 2+4 and C major or Mixolydian 3+4, all with ranks 3 and 1, work at bar 8. The latter three also work at 40–79 without breaking a tie.

## 4. Combine changes only where needed

Among the nine non-Phrygian cases still without a solution, [joint planning with a tie break](../output/pair-combinations.tsv) solves C major 3+4, ranks 1 and 2, at bar 3. The same case works at 41–81 without a tie break. The other eight are C major and Mixolydian, 2+2 and 5+5, cantus rank 1 and either moving rank. All eight require 41–86 with joint planning on the original grids. These [minimum joint edits](../output/pair-joint-ranges.tsv) apply to replacement lines. Match the limits and any tie break on both cards.

## 5. Phrygian cadences

The previous cadence test fixed degrees two and seven at D natural and B natural in C. No added voice could supply D natural in C Phrygian. Changing the range or rhythm alone could never fix that contradiction.

### Reading the 1989 edition

Page numbers refer to Salzer and Schachter, *Counterpoint in Composition*, Columbia University Press, 1989.

- Page 10 and Example 1-19 identify the descending semitone to the final as Phrygian's leading motion. The seventh is rarely raised. Page 403 explains how Josquin supports F over D in E Phrygian and why raising F to construct a dominant would lose the modal characteristic.
- Pages 32–34 and Examples 1-78–80 require both neighbors of the tonic in a complete consonance. The voices approach the tonic in contrary motion. Page 51 applies the complete-chord condition to second species. Page 334 refers combined-species cadences back to Chapters 1–5.
- ReaForm applies those principles to three voices. This is an interpretation across chapters. The authors do not give a separate Phrygian formula for every Chapter 9 placement. The option selects the unraised seventh throughout the close. It makes no claim that raised sevenths never occur historically.

In C Phrygian, D♭ descends to C and B♭ rises to C. F completes the chord and steps to E♭, with G also possible in the middle voice if the motion rules permit it. B♭ or D♭ can be lowest. The D♭ bass is the first inversion derived from the earlier placement principles. The final chord has C in the bass. The generator checks each resolution in its own voice and register, forbids doubling the modal leading tone, and retains the ordinary overlap, perfect-interval, dissonance and suspension checks.

### Using the verified settings

Select **Salzer & Schachter (1989)**, **phrygian**, **Two moving voices** and **Phrygian cadence** on Combined species. For a new cantus, match those settings on the planning card, use automatic direction and select **Search cantus and both lines together**. For 2+3, enable the passing-motion check. Leave imitation off. The recipe field is `phrygian_cadence=true`. Absent or false preserves the old behavior. No proposed limit or melody is applied automatically.

| Pair | Original at 41–79 | New line at 41–79 | New line at 34–79 | Extra original lines possible with wider limits |
| --- | ---: | ---: | ---: | ---: |
| 2+4 | 1 | 4 | 1 | 3 |
| 3+4 | 1 | 3 | 2 | 1 |
| 2+2 | 2 | 4 | 0 | 4 |
| 2+3 | 3 | 3 | 0 | 3 |
| 5+5 | 2 | 4 | 0 | 4 |
| Total | 9 | 18 | 3 | 15 |

The first three columns of results partition the 30 cases. The last overlaps the new-line columns. [Inspect the cantus and final two sonorities](../output/pair-phrygian.tsv). All use the original rhythms. The three lower-limit changes are for soprano cantus with 2+4 moving rank 1 and 3+4 moving rank 1 or 2. With automatic joint planning and these grids, 34 is the highest working lower limit. Both partners lie below the cantus, so raising 79 cannot help.

The [15 additional fixed-cantus options](../output/pair-phrygian-ranges.tsv) were checked in increasing total semitones through twelve. Pitches outside the scale and endpoints beyond the outer cantus cannot add candidates. Some solutions extend as low as MIDI 29. The other six cases have no verified fixed-line option within this sweep. The new lines give feasible alternatives without claiming global impossibility or preferred musical quality.

## Reproduction

From the repository root use the baseline files from the fixed-input audit. The first command is optional. The public verification checks pitch, timing and placement of each chosen cantus, absence of input mutation, partner limits and full evaluation before including a choice in the report.

```text
lua scripts/plan_pairs.lua
lua scripts/joint_pairs.lua
lua scripts/pair_ranges.lua
lua scripts/pair_wide.lua
py -3.13 -B scripts/verify_pair_minima.py
lua scripts/pair_rhythms.lua
lua scripts/pair_combinations.lua
lua scripts/pair_joint_ranges.lua
lua scripts/verify_pair_options.lua
lua scripts/verify_phrygian.lua
lua scripts/phrygian_ranges.lua
py -3.13 scripts/pair_report.py
lua reaform/tests/runner.lua --stackedit
```
