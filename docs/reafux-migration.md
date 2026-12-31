# ReaFux musical rule audit

The implementation notes and trial counts below describe the initial migration. The [December 28 acceptance report](textbook-acceptance.md) supersedes them for ties, leap limits, minor inflection, fourth-species planning, three-voice placements, regression results and remaining exceptions.

Snapshot taken 2026-12-27 from the sibling working tree at f716276. It had local changes including project-native callbacks and a generic duet family. No ReaFux files are required at runtime. Run Lua 5.4 with scripts/audit_reafux.lua from ReaForm to refresh [obligations](reafux-inventory.tsv) and [policy switches](reafux-policy.tsv).

Eight catalogs contain 137 obligations across 81 distinct IDs. Eight shared IDs recur across catalogs. All 137 carry ReaFux's implemented label and every listed implementation and test path opened successfully. This checks traceability only. The 242 distinct preset/switch/severity combinations describe configuration, not 242 independent predicates. Combined species and chorale contain only the shared obligations despite having dedicated code. A catalog-only migration would miss both.

## Enforcement and disposition

Paths below refer to ReaFux src. The inventory retains the original source lines, risk, voice count encoded in IDs, implementation and test references for each obligation.

| Family | Generation and validation sites | Migration decision |
| --- | --- | --- |
| Shared definitions, voice order and layers | engine/event_grid, species/species_rules, engine/rules/families and project_native_callbacks | Derive time and voice relationships from material. Keep host callbacks out of search. |
| CF | cantus/cantus_generator filters intervals and selects contour before cantus_validator checks length, canonical rhythm, tonal, melody, contour and balance | Separate hard limits from shape preferences. Test malformed material before pitch search. |
| FS2 | species/first_species consonantCandidates, passesHard2, score2 and species_rules.validateFirstSpecies | Move consonance out of candidate enumeration so disabling the rule is meaningful. Reuse motion checks in evaluation. |
| FS3 and other three-part rules | species/three_part_support.validateStructuralPrefix, three_part_sonority and generateCompositeThreePart | Pairwise checks alone cannot establish completeness, doubling or contextual fourths. Preserve as distinct obligations. |
| SS, TS, T31 | species/second_species and third_species generateTwoPart and validate | Separate subdivision from weak-position permission. Test passing motion with both neighbors present. |
| FO, FI | species/fourth_species and fifth_species generateTwoPart and validate, engine/controlled_dissonance | Represent held notes by duration. Test preparation, accented pitch and resolution separately. |
| Combined | species/combined_species.generate, validateInterVoice and validate | Check sounding pitches across voices on a common timeline. |
| Chorale | chorale/chorale.generateProgression, generateFourPart and validate | Keep chord vocabulary and voicing policy separate from the search algorithm. |

## Discrepancies and regression anchors

- DEF-EVENT-CF is marked implemented while its remediation still calls for integration into every validator. Recheck timing at the material boundary.
- tests/test_cantus.lua checks configurable bounds 5–20 while CF-DATA specifies 8–16. Use 8–16 for the textbook generator. Short reference melodies in counterpoint are separate inputs.
- tests/test_species.lua UAT 12.1 labels G F G A G F C as stepwise despite its final ascending fifth. Preserve this example as a deliberate cadence disagreement. UAT 12.2–4 supply negative seconds and parallel fifth/octave fixtures.
- RuleProfile severity, generator filtering and canonical diagnostics are separate paths. A switch in a preset does not prove that a generator honors it. Use one predicate for both incremental search and completed-line checks. Keep hard limits, weighted preferences, informational findings and disabled rules distinct.
- MIDI pitches alone cannot prove enharmonic correctness. Spelling, source-specific exceptions and complete three-part coverage require additional tests before claiming equivalence.

## Runtime migration

The graph loads only named entries in reaform/rulesets/library.lua. A generator operation stores its library key, seed and options. It uses zero inputs for cantus, row and chorale, or exactly one reference for species. The existing revision, pin, audition, overlay and propagation paths handle the resulting material. Saving a take creates a separate source. Graph generation has no direct MIDI write step. Normal downstream bindings still apply.

Run the following from a Lua script at the repository root.

```lua
local R = require("main")
local cf = R.generate("cantus", {seed=3, length=10})
assert(cf.ok)
local options = {reference=cf.data.generated.properties, seed=1,
    rules={contrary={level="preference", weight=1.25}}}
local cp = R.generate("counterpoint", options)
assert(cp.ok)
options.candidate = cp.data.generated.properties
local result = R.evaluate("counterpoint", options)
assert(result.ok)
local report = result.data.evaluation
print(report.passed, report.score)
for _,finding in ipairs(report.metadata.diagnostics) do
    print(finding.id, finding.detail.level, table.concat(finding.detail.positions, ","))
end
```

Use an integer seed. Search ranks candidates locally with deterministic variation, then backtracks within a budget of 40,000 candidate visits by default (maximum 100,000). The seed affects traversal and can yield duplicate takes. No solution means search exhausted the available choices for this recipe. Changing the seed alone cannot change feasibility. Budget exhaustion is reported separately. Scores sum configured contributions across positions and are comparable under the same rules, reference and grid. A high score can coexist with a failed mandatory rule.

Rule levels are error (reject), warning (penalize), preference (reward satisfaction), info (report) and off (skip). Grid, voice layout and candidate vocabulary remain structural choices. For instance, disabling an SATB check does not expand the chord vocabulary. Malformed material or a rhythm mismatch returns an API error. A well-formed line with musical violations returns an evaluation report with failed IDs. Positions are one-based note or sonority indices. Stored recipes use the current implementation when rerun. Keep an independent take for archival playback.

## Coverage by family

| Library key | Implemented behavior | Limits relative to ReaFux |
| --- | --- | --- |
| cantus | CF-DATA and CF-RHY-1 grid, tonic and degree-two cadence, step majority, interior climax, leap recovery, arch preference, three-note cell check | Partial CF-MEL-1, CF-CON-1 and CF-BAL-1. No spelled intervals, raised minor leading tone, full sequence or outline tests. Maximum leap is a fifth. |
| counterpoint | FS2 1:1, register, position-dependent opening, consonance, crossing, overlap, parallels, direct perfects, simultaneous leaps, high point, contrary step into octave or unison | No complete imperfect-chain cap or rare tied expedients. Arbitrary reference endings use relative motion instead of validating the full cantus. |
| species_2, species_3, species_31 | SS2, TS2 and T31 grids at 2, 4 and 3 subdivisions, passing dissonance, neighbors in third, structural perfect motion | Final whole note. No full recurrence, late leading-tone or cambiata exception model. |
| species_4 | FO2 half rest, held preparations, downward step after a dissonant suspension, final tie break | Ties use sustained duration. Parallel preparations are advisory and structural parallels are hard failures. Limited flexibility when no strict chain exists. |
| species_5 | FI2 half rest, patterned quarters and eighths, passing and neighbor figures, penultimate suspension grid | Fixed rhythmic plan with pitch variation. No general ornament grammar or decorated closing choice. |
| combined | FS3, SS3 and TS3 layouts via ratio 1, 2 and 4, also ratio 3. FO3 and FI3 layouts via texture 4 and 5. Shared low-to-high ordering, middle cantus, pairwise motion, support consonance, passing or suspended dissonance and bass close | Fixed voice roles. Partial triad quality, spacing, doubling, inversion, incomplete chord, melodic and cadence coverage. No arbitrary voice permutations or orchestration templates. |
| chorale | Four voice ranges, spacing, complete root-position triads, doubling preference, dominant leading tone resolution, parallel and overlap checks | Default degrees 1,4,5,1. Pass degrees as an array via Lua for other progressions. No figured bass, inversions or full harmonic analysis. |
| twelve_tone | Twelve distinct pitch classes on a fixed grid | Independent control experiment. The older serialism prototype remains available separately. |

Use monophonic contiguous equal-duration references starting at beat zero with 3–32 notes. Cantus generation uses 8–16 notes. Supported modes are major, minor, dorian, phrygian, lydian and mixolydian. Tonic is a MIDI pitch, default 60. Set mode and tonic on each recipe. Combined and chorale evaluation expect one MIDI channel per voice from bass upward, starting at channel zero. The standalone API supplies a seed-3 demonstration cantus when reference is omitted. Graph recipes require an actual connection.

## Validation on 2026-12-27

From the repository root with Lua 5.4, run these commands. Only the catalog refresh and sibling comparison need ReaFux.

```text
lua reaform/tests/runner.lua --stackedit
lua scripts/audit_reafux.lua
lua scripts/check_generation.lua 32
lua scripts/compare_reafux.lua 8
```

All 352 tests passed, including simulated graph creation, changing a seed, preserving a take, JSON round trip, propagating a changed reference and rejecting unknown modules. Native REAPER interaction, listening and live MIDI publication were not tested for these additions.

The batch used C major and seeds 1–32, generating a matching cantus for each relational trial. Each successful output was checked with the same rules. Of 320 primary attempts, 286 passed and 34 had no solution. No search hit the budget. Retrying those failures below the reference found 13 further solutions. The benchmark does not silently change voice placement.

| Generator | Primary passes / 32 | Distinct outputs | Additional below |
| --- | ---: | ---: | ---: |
| Cantus | 32 | 31 | — |
| First | 25 | 24 | 3 |
| Second | 30 | 30 | 2 |
| Third | 32 | 32 | 0 |
| Fourth | 12 | 10 | 3 |
| Fifth | 27 | 27 | 5 |
| Three against one | 32 | 32 | 0 |
| Combined, ratio 2 | 32 | 32 | — |
| SATB | 32 | 30 | — |
| Twelve-tone | 32 | 32 | — |

The independent comparison generated ten-note C major examples with seeds 1–8 in each project and evaluated them in the other. ReaFux reported zero hard errors on 8/8 ReaForm cantus lines and 5/5 available first-species lines. ReaForm found no first-species solution for seeds 4–6. ReaFux returned no cantus for seed 5. ReaForm accepted 6/7 available legacy cantus lines and 0/7 legacy first-species lines. All seven failed CF-MEL-1, six also failed FS2-REG and FS2-CAD. This is evidence of incompatible policies and generated behavior. Neither engine is an oracle. The comparison converts pitches onto an equal grid and cannot assess original spelling, articulation or timing.
