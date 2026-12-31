# Counterpoint in Composition · edition audit

**Follow-up** — This audit records the starting behavior of Textbook v1. The [1989 profile and reassessment](edition-1989.md) implement the selected exercise variants separately. The five cases now succeed at their original limits with automatic direction. On p. 7, the summary specifies reversal after leaps larger than a third, supporting the existing fourth threshold.

Felix Salzer and Carl Schachter, *Counterpoint in Composition: The Study of Voice Leading*, Columbia University Press, Morningside edition, 1989. The copyright page (PDF 4) identifies a reprint of the 1969 text with a new preface. The supplied edition is the authority for book claims. The [local policy](textbook-v1.md) still defines how saved Textbook v1 studies run.

**Verdict — partial coverage.** The old 12-section inventory measures ReaFux coverage. It cannot establish fidelity to the ten chapters of this book. The five reported minimum range increases are properties of the v1 search domain. The edition gives reason to revisit that domain before recommending those increases as musical necessities.

## Evidence and limits

All 493 scan pages were processed locally with OCR. I used the contents, subject index, targeted passages and visual checks of key pages, including the notation and captions on pp. 51, 54–55, 63, 71, 77, 103 and 329. This is a chapter-level audit with selected executable checks. Individual examples, exceptions and analytical reductions have not all been adjudicated. No score or OCR corpus is part of the audit deliverable.

References below use printed folios. For the supplied scan, p. 3 is PDF 20 and p. 113 is PDF 130. Part II starts on PDF 131. From p. 117 through p. 452 add 15. PDF 467 and 468 both show p. 452. From pp. 453–467 add 16. Use printed headings when locating the indexes.

## Why the five range cases need another review

Pages 51–53 require complete consonant support for the cadential leading tone. Page 55 separately permits an incomplete first half of a measure to be completed on the second half. That second note still needs a melodic purpose. Requiring a complete chord on **every** interior downbeat conflates these two conditions. The same permission cannot be assumed for every texture.

Run `lua scripts/audit_salzer_schachter.lua` from the root. The [diagnostic](../scripts/audit_salzer_schachter.lua) generates a descending cantus close with the older profile, holds the resulting reference and study fixed, then evaluates the same notes under v1. All cases use a high cantus, moving bass, 2:1 and partner seed 1. Positions below are one-based half-note slots.

| Mode and tonic | Cantus seed | Original limits | Older profile | v1 error positions in combined.sonority |
| --- | ---: | --- | --- | --- |
| C major | 1 | 41–79 | pass | 5, 7, 17 |
| C major | 4 | 41–79 | pass | 5, 7, 17 |
| F major | 2 | 46–84 | pass | 5, 7, 17 |
| D minor | 1 | 43–81 | pass | 15, 17 |
| C Dorian | 3 | 41–79 | pass | 5, 15, 17 |

In each study the penultimate bar has two distinct pitch classes at slot 17 and three at slot 18. Only the sonority diagnostic rejected these studies under v1. The older profile supplies comparison material. Each study still needs independent review of the second half's function, cadence, other bars and modal context. **No edition-specific minimum has been established.** Existing v1 advice remains manual and scoped to that profile.

## Part I · elementary exercises

| Printed pages | Source distinction | ReaForm finding and next check |
| --- | --- | --- |
| 3–11 | Eight to sixteen tones is the ordinary cantus length. The low climax discussed on p. 5 is deferred until two-part work. Page 7 gives general guidance about reversing after a fifth or more. | `cantus.lua` makes length and a unique interior high point mandatory. `line.lua` enforces reversal from a fourth. Test fourth and fifth separately and distinguish a recommendation from a prohibition. |
| 12–24 | The fourth between two voices is dissonant. First-species unisons belong at boundaries. An upper opening unison depends on the ensuing motion, pp. 19–20. | `voice.lua` handles consonance and boundary spacing. FS2-OPEN excludes a normal upper unison outright. Pair a descending reference opening with a crossing counterexample. |
| 25–38 | Bass position changes the meaning of upper intervals. Incomplete chords, doublings and cadence approaches have separate conditions, pp. 27–34. | `sonority.lua` distinguishes bass-relative forms. Audit each cadence alternative and the similar-motion exception on p. 34 before claiming complete coverage. |
| 39–55 | Check accented and afterbeat perfects separately, pp. 41–42. A three-part opening may include a rest, p. 51. Later completion of a chord is possible, p. 55. | The 2:1 grid forces an initial attack. Inspect both `combined.sonority` and the backward pruning in `prepare_paths`. Changing the evaluator alone would still discard valid paths. |
| 56–73 | Ascending cambiata is permitted, Ex. 3-23, p. 63. Third-quarter starts are discussed. Page 71 permits controlled crossing with reassignment of bass function and a possible opening rest. | `figures.lua` recognizes descending cambiata within one bar. `combined.lua` enumerates fixed vertical ranks. A crossing needs stable voice identity and a separate sounding bass. Disabling a crossing diagnostic alone cannot supply either. |
| 73–77 | Three against one can start with a beat of rest. Its weak beats and return of the leading tone have explicit conditions. The two four-note idioms do not fit. | Pickup is supported here. Verify early and late leading tones and test each weak position separately. |
| 78–100 | Page 86 permits interrupting syncopation under second-species rules. Pages 90–95 distinguish possible and preferable resolutions according to bass and added tone. | `grid.lua` fixes the tie sequence. Existing fourth-species success rates cover that restricted rhythm. Test a legal break, an unresolved dissonance at a break and the return to ties. |
| 101–113 | Pages 102–103 distinguish an untied half following two quarters from a tied continuation. Eighth pairs have metrical and melodic constraints. Page 110 discusses a cadential exception. | The default florid rhythm includes `short_long`. The probe generated and re-evaluated the untied pattern in body bars 4 and 7. Audit `turn` and `running` for third-quarter eighths and test cadence context separately. |

The diagnostic also checks pickup requests on the 2:1, 4:1 and 3:1 duet grids. Their first attacks were at 0, 0 and 1/3 of a bar respectively. It checks the assigned cambiata's first step in both directions and finds zero pre-final downbeat attacks in the fourth-species grid. These are local capability checks. They do not certify whole musical exercises.

## Part II · composition and later qualifications

| Chapter and pages | What changes | Coverage |
| --- | --- | --- |
| 6 · 117–152 | Direct use of species in composition leads into chord prolongation and larger harmonic organization from p. 144. | The same surface intervals can serve different structural roles. Keep application examples separate from elementary acceptance tests. |
| 7 · 153–244 | Unfolding and inner voices, prolonged chords (177), changing dissonance treatment (178), articulation (189), harmony (200), chromaticism (210) and apparent perfect parallels (222) require a longer context. | No demonstrated structural reduction that can adjudicate these cases. Compare surface and reduced motions before allowing exceptions. |
| 8 · 245–328 | Chorale texture adds embellishment and phrase planning. The tasks progress from a phrase (273) to groups (293) and entire settings (305). | `chorale.lua` supplies SATB spacing and complete root-position triads. Test phrase boundaries, inversions and nonchord tones separately. |
| 9 · 329–394 | Two simultaneous moving parts create five pairings. In 2+2 each line relates to the cantus while the equal-value moving lines must be mutually consonant (330). Later combinations change accent and suspension handling. | ReaForm's Combined species card has one moving line and a whole-note support. Its 36 placements and textures do not test Chapter 9. Build separate cases for 2+2 (330), 2+3 (334), 2+4 (342), 3+4 (345) and imitative 5+5 (351), then review compositional uses from 358. |
| 10 · 395–467 | Historically ordered analyses show how techniques interact in different styles. | See [20 contextual studies and listening notes](chapter-10-listening.md). An observed exception in one composition cannot by itself authorize a general exercise rule. |

## Implementation order

1. Preserve v1 replay. Add paired decisions with printed page, example, voice roles, meter, severity and expected location for a separately versioned edition profile. Start with pp. 51–55 and 102–103, where the current checks can reject permitted structures or accept prohibited ones.
2. Update generation, evaluation, backward pruning and cadence feasibility together in the ruleset package. Recheck the five cases with independent judgments, then rerun the range matrix. Keep advice opt-in and withhold it on incomplete proof.
3. Add pickups, directional figures, interrupted ties and crossing-aware voice identities. Compare evaluated and generated material under each supported placement.
4. Treat Chapters 6–10 as distinct analysis, chorale and multi-line tasks. Keep all musical interpretation in optional rulesets. Retain the engine isolation test for every change.
