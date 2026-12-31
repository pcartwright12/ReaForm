# Textbook parity plan

Textbook parity means ReaForm can explain, evaluate and generate the exercises covered by the agreed text under an explicit policy. A second requirement applies throughout. **The core generation engine must work with the entire species counterpoint package absent.**

The [original acceptance results](textbook-acceptance.md) establish the baseline. The [Textbook v1 report](textbook-verdict.md) records the six phases and the limits of the evidence. Full certification remains open.

## Phase 1 — Enforce the engine boundary

| Owner | Responsibility |
| --- | --- |
| Core generation and evaluation | Dispatch an injected strategy, traverse opaque candidates, apply generic severity and weights, manage seeded ordering and budgets, return diagnostic IDs, locations and outcomes. |
| Ruleset package | Declare the domain, inputs and options. Own musical representations, pitch spelling, voice roles, cadence planning, rhythmic grids, legal candidates, predicates, scoring, pruning, history keys and rendering. |
| Application and REAPER adapters | Register available packages, render controls and findings, preserve recipe versions, preview and play material. |

1. Remove the implicit `counterpoint` domain in `reaform/engine/rule_search.lua`. Require an explicit domain at compilation. Declare it in the cantus, first-species, subdivision and combined specifications. Check saved identities and existing external callers before changing the contract.
2. Trace imports from generator, evaluator, search and graph execution. Replace direct concrete library lookups in `relational_engine.lua` and `composition_graph.lua` with a supplied registry interface for input counts, validation and execution. Wire built-ins at application startup. Preserve the allowlist for saved recipes.
3. Keep the existing prepare, domain, rule, prefix-key, read and render hooks generic. Keep backward cadence filtering and partner planning inside the package. Handle note annotations through material metadata or package adapters. A new species rule should require no engine edit.
4. Add a clean-process test that blocks counterpoint imports, then generates, evaluates and round-trips a synthetic nonmusical sequence and a twelve-tone row through direct and graph paths. Test a missing package, invalid domain, determinism and budget exhaustion. Add a dependency check to the standard runner.

**Exit when** the isolated tests and existing suite pass, old recipes retain their IDs and seeds, and the engine contains no species defaults, predicates, imports or option branches. Run these checks on every subsequent phase.

## Phase 2 — Define the authority and coverage

Use the twelve sections of ReaFux's `tests/TEXTBOOK_RULES_SOURCE_OF_TRUTH.md` as the working index. Record the textbook edition, section and page for each claim where available. Flag unverified interpretations for review. The ReaFux implementation and its presets are comparison evidence.

- Reconcile the [137 catalog entries](reafux-inventory.tsv) and [policy switches](reafux-policy.tsv) against the text and uncatalogued combined-species code. Account for shared IDs, missing obligations and contradictory interpretations.
- Create a versioned coverage table with source, voice count, species, applicability, exceptions, severity, expected diagnosis, implementation, test IDs and review status. Distinguish prohibitions, preferences and permitted alternatives. Keep legacy compatibility separate from the textbook profile.
- Cover cantus, two- and three-part species 1–5 and three against one. Track SATB, notation-engine limitations and live project editing separately. Record any additional exercise types discovered during source review before freezing scope.

**Exit when** each source obligation has a disposition and each ambiguity has an explicit review decision or a visible blocker. An undocumented exception cannot count as a pass.

## Phase 3 — Build independent musical tests

Create hand-annotated original exercises and authorized reference fixtures outside the production rulesets. Record the expected outcome before running ReaForm. Reserve a separate set for final verification.

- Give every hard rule a legal case and a minimal violation. Include a valid exception and a near miss wherever an exception exists. Assert rule ID, severity, bar, subdivision and affected voices. Test preferences with ordered pairs and warnings with expected locations.
- Preserve the seven ReaFux first-species examples exactly. Test attacks versus ties, medial unisons and cadence direction independently. Document why the two profiles agree or disagree on each example.
- Retain the independent fourth-species enumeration. Build a small exhaustive three-part checker with independent interval and motion calculations. Avoid production predicates, pruning and memoization. Include solvable and impossible inputs.
- Test spelling against independently expected letters and interval qualities, including octave boundaries, raised degrees, enharmonic substitutions and missing MIDI metadata. Round-trip pitch equality alone cannot establish spelling correctness.

**Exit when** every obligation has reviewed evidence, every chapter has held-out cases, and the baseline report lists all discrepancies before corrective work begins.

## Phase 4 — Close musical gaps in the package

Work through the following groups in order. For each discrepancy, reproduce it, correct the package, then rerun prior groups. Record the source and a regression test with each correction.

1. **Cantus and shared definitions.** Verify modal spelling, altered intervals, melodic limits, recovery, contour and cadential inflection.
2. **First species in two and three parts.** Verify openings, vertical legality, inversion and doubling, pairwise and collective motion, spacing, ties, repeated intervals and closes.
3. **Second, third and three against one.** Check structural and intervening beats separately. Test passing tones, neighbors, cambiata and double neighbors, including incomplete figures and unsupported placements.
4. **Fourth and fifth species.** Check preparation, sustained pitch, dissonance and resolution against each support. Verify decorated resolutions, permitted breaks in syncopation, entry rests, mixed note values and rhythmic continuity. Compare the accepted rhythm vocabulary with the source.
5. **Combined textures.** Repeat the applicable tests in every voice assignment. Verify that a legal ornament in one pair cannot conceal a violation in another. Exercise all source-required modes and placements.

**Exit when** the textbook profile matches every reviewed development verdict and location, each preference behaves as specified, and generation preserves all supplied references. Keep provisional interpretations visible.

## Phase 5 — Establish search correctness and reliability

Separate musical feasibility from performance. Report success, proven infeasibility, exhausted candidate domain, budget exhaustion and invalid input independently. Reserve proven infeasibility for cases with a complete independent check.

| Baseline | Required investigation |
| --- | --- |
| Fixed seed-3 cantus passed 24/36 three-part combinations | Diagnose each of the 12 failures. Find a witness or document why the constraints conflict. Compare pruned and unpruned search on bounded cases. |
| Planned references passed 36/36 | Repeat across multiple seeds, modes and ranges. Report planning retries and diversity separately from fixed-reference success. |
| Fourth species passed 18/32 unplanned above | Preserve the frozen 64-placement comparison. Test additional references above and below and report success among independently feasible inputs. |
| Full suite passed 567 tests | Keep regression coverage and add independent verdicts. Track elapsed time, visited candidates, limits and the slowest reproducible recipes. |

For small domains compare complete solution sets with pruning and memoization enabled and disabled. Include rule overrides that change which histories matter. For larger cases use independent legal witnesses and fixed budgets agreed before tuning. Never replace a fixed reference, relax a rule or hide a timeout to improve a rate.

**Exit when** bounded comparisons agree exactly, all feasible acceptance cases generate within the agreed budget, all outputs pass independent checks, and every original failure has a reproducible explanation. Unresolved cases stay open.

## Phase 6 — Verify in REAPER and publish the verdict

Run the held-out corpus once the implementation and policy are frozen. Check direct API, saved graph, reload and native workbench results against the same expected verdicts. Recheck all 36 combinations, both two-part placements, ornament controls, note spelling, ties, diagnostics, rerolls and independent takes. Verify project and transport isolation in a blank REAPER instance.

Audition representative examples with distinguishable voices and review individual lines, suspensions and cadences. Record musical review separately from muted playback and timing tests. Compare written pitches in the inspector with notation and document any engraving differences.

**Release gate** — Publish a versioned chapter-by-chapter report with source decisions, held-out results, reproduction commands, fixed and planned statistics, unresolved differences and the engine isolation result. Claim parity only for reviewed coverage with zero unexplained disagreements, zero hard-rule violations and no missing required cases. If a held-out case exposes a defect, add it to regression coverage and verify the fix against fresh independent cases.
