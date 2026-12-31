# Chapter 9 · Fixed-reference feasibility

The [subsequent reassessment](chapter-9-options.md) identifies verified alternatives for 71 cases when specific inputs may change.

**Four recoveries, 101 proven empty cases and no unresolved searches** among the 105 previous failures. All 75 original successes still generate identical material. The complete matrix now has 79 successes in 180 cases.

[Filter the case-by-case ledger](../output/pair-frontiers.tsv) by `before` (none or budget), pair, mode and voice ranks. Voice 1 is lowest. The first number of a pairing belongs to the moving rank. The remaining rank takes the second species in the pair. Bar and quarter are one-based. The raw quarter offset starts at zero.

## Recovered studies

| Mode | Pair | Cantus rank | First moving rank | Other rank |
| --- | --- | ---: | ---: | ---: |
| C Mixolydian | 2+4 | 2 | 3 | 1 |
| C major | 3+4 | 2 | 1 | 3 |
| C Mixolydian | 3+4 | 2 | 1 | 3 |
| C major | 5+5 | 3 | 1 | 2 |

All four had exhausted the normal 40,000-candidate search. Generate with the same settings as before. The new path is automatic after a failed default search and the resulting take is evaluated again. It changes no settings. [Regression tests](../reaform/tests/test_pair_search.lua) replay the saved graphs, verify every cantus event and check the additional voices against MIDI 41–79.

## What fails and where

| Pair | Previous failures | Recovered | Empty cadence domain | Other dead ends before bar 9 | Other dead ends in bar 9 | Other dead ends at the final attack |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2+4 | 29 | 1 | 6 | 12 | 7 | 3 |
| 3+4 | 31 | 2 | 6 | 20 | 0 | 3 |
| 2+2 | 18 | 0 | 6 | 2 | 8 | 2 |
| 2+3 | 8 | 0 | 6 | 0 | 0 | 2 |
| 5+5 | 19 | 1 | 6 | 0 | 10 | 2 |
| Total | 105 | 4 | 30 | 34 | 25 | 12 |

- All 77 earlier no-solution cases were confirmed. Of 28 budget limits, 24 also have empty solution sets.
- All 30 Phrygian cases have a direct contradiction at the penultimate attack. The fixed line supplies D flat (MIDI 61). The existing cadence requires a complete supported chord containing D natural and B. No permitted three-note chord contains all three pitch classes. Some paths also die earlier.
- In the other 71 cases, individually available sonorities fail to form a complete connected path. The independent checker records the first attack with no reachable state. That attack identifies where all possibilities have disappeared. It does not isolate one rule as the cause.
- Suspension pairings account for 32 of the 34 non-Phrygian failures before bar 9. A pitch held across the barline has to serve both its preparation and its new position. Testing the cadence alone would miss these failures.

## Proof boundary

The inputs are the 1989 ReaForm profile, seed 3 fixed ten-note cantus per mode, seed 1 partner, MIDI 41–79 for both added lines, default hard rules and attack grids, fixed placements, 2+3 interaction enabled and no optional imitation or broken tie. The [Lua audit](../output/pair-proof.tsv) includes the actual fixed pitches.

These are impossibility results for those inputs and the implemented rules. They cannot establish impossibility across every historically permitted treatment. Different rhythmic cells, a planned cantus, a different cadence policy or expanded ranges give different problems. In particular, the original verified advice already identifies wider-range solutions for C minor 2+3 (1,2) and C Lydian 2+4 (1,2 and 1,3) and 5+5 (1,3). No advice was applied.

## Two checks

1. The [ruleset search](../reaform/rulesets/counterpoint/pair_search.lua) enumerates permissible pitches independently of the seeded generator's backward pruning. It tries reachable chords with memoized failures. The state retains sounding and accented pitches and approaches needed to check dissonance, including movement subdividing a tie. An initial pass omits two long-history restrictions to prove dead ends cheaply. If a path needs a second pass, the search also records interval runs and incomplete accents. Every returned path must satisfy all hard predicates and the rendered fallback must pass ordinary evaluation. Existing successes, custom budgets, policy overrides, imitative variants, interrupted ties and internal planning probes retain their previous generation path.
2. A separate [Python enumerator](../scripts/check_pair_frontiers.py) rebuilds the five rhythm grids in quarter units and computes every reachable state attack by attack from the recorded cantus. It does not import ReaForm. It independently tests chord forms, moving-voice relationships, rests, holds, dissonance preparation and release, melodic spelling, rank, overlap, motion and cadence. It omits the structural run limits, so it may admit extra paths. An empty set even here proves failure under the stricter rules. All 101 negatives have an empty set. Successes rely on evaluated Lua witnesses.

## Reproduce

Keep the [original baseline](../output/pair-matrix.tsv). Run these commands in order from the repository root.

```text
lua scripts/check_pair_matrix.lua
lua scripts/audit_pairs.lua
py -3.13 scripts/check_pair_frontiers.py
lua reaform/tests/runner.lua --stackedit
```

The [current matrix](../output/pair-matrix-current.tsv) uses public generation and evaluation. The audit also compares the original 75 takes with the unchanged seeded generator. The Python checker requires agreement across the two searches and all 180 public outcomes.
