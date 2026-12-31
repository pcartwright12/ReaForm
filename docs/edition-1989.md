# Salzer & Schachter (1989) in ReaForm

The [advanced studies guide](advanced-studies.md) covers the new imitation, prolongation and soprano harmonization cards, including the optional extension of the original 5+5 answer.

This opt-in profile implements selected exercises from the Morningside edition of *Counterpoint in Composition*. The [source audit](salzer-schachter-1989.md) describes the original discrepancies. Page numbers below are printed folios.

## Using the profile

On a cantus or species card, select **Salzer & Schachter (1989)** and save the recipe. For a planned exercise, match profile, key, placement, rhythm and limits on the partner card and use partner seed 1. A fixed cantus stays fixed. New cards still start on Textbook v1. Opening an existing document does not migrate it.

For the Lua API, use `profile="salzer_schachter_1989"`. For example, this C major case now works inside MIDI 41–79.

```lua
local R=require("main")
local profile="salzer_schachter_1989"
local plan={profile=profile,seed=1,fit_combined=true,cantus_voice=3,moving_voice=1,ratio=2}
local ref=assert(R.generate("cantus",plan).data).generated.properties
local study={profile=profile,seed=1,reference=ref,cantus_voice=3,moving_voice=1,ratio=2}
study.candidate=assert(R.generate("combined",study).data).generated.properties
assert(R.evaluate("combined",study).data.evaluation.passed)
```

## Five range cases

All five use 2:1, a moving bass and a top cantus. With automatic direction, each can close through degree two in the cantus. The minimum expansion is **zero**. The penultimate bass enters against two distinct pitch classes and completes the chord with the leading tone on the second half. The bass then rises a semitone to the tonic. The leading tone still needs complete consonant support. The planner checks that requirement before searching the prefix.

| Key | Seed | Original, automatic or locked descending | Locked ascending |
| --- | ---: | --- | --- |
| C major | 1 | 41–79 | 36–79 |
| C major | 4 | 41–79 | 36–79 |
| F major | 2 | 46–84 | 41–84 |
| D minor | 1 | 43–81 | 38–81 |
| C Dorian | 3 | 41–79 | 36–79 |

A locked ascending cantus holds the leading tone throughout the penultimate bar, so both halves need complete support. For each case, a separate cadence enumerator ruled out all 15 lower, upper and split changes totaling zero through four semitones. At five, lowering the floor produced a complete study. ReaForm shows advice after verifying the proposed edit and leaves the recipe unchanged. The [v1 minima](textbook-verdict.md#minimum-range-adjustments) continue to apply to that older profile.

## Exercise choices

| Book | Inspector or API | Behavior |
| --- | --- | --- |
| pp. 5–7, 19–20 | First species | Opening upper unison is available. Crossing and overlap still constrain the next attack. Page 7 summarizes the change of direction after leaps larger than a third, so the fourth remains covered. |
| pp. 39, 51–55, 71, 77 | Rest for the first subdivision, `pickup=true` | Available in 2:1, 3:1 and 4:1. In three-part 2:1 a partial downbeat may proceed to completion or a controlled passing tone. The strict v1 blanket downbeat requirement is absent. |
| pp. 62–63 | `figure="ascending_cambiata"`, `figure_bar=2` | Choose the upward form explicitly or use `cambiata` for either direction. In third species, `figure_beat=3` spans the barline. |
| p. 71 | `ratio=4, moving_voice=2, cross_bar=4` | Place the middle line below the original bass for one interior bar. The bass function follows sounding pitch, channels retain melodic identity and ranks return afterward. Use a full opening bar. |
| p. 86 | `break_bar=4` | Interrupt the tie into a specified downbeat, with untied half notes and a return to syncopation. Choose bar 3 through the third-last bar. Match this on a fourth-species plan and its partner. |
| pp. 102–103, 110 | Fifth-species rhythm cells | Use `early_pair` or `late_pair` on quarter two or four. The pair moves by step and leaves by step. A small third may lead into it. Use `tied_quarters` for two quarters and a half tied across the next downbeat. Its release uses the next bar. An ordinary untied `short_long` is excluded. The cadence uses its own grid. |
| pp. 329–353 | Two moving voices (chapter 9) | Set `pair` to `"2+2"`, `"2+3"`, `"2+4"`, `"3+4"` or `"5+5"`. The moving rank takes the first listed species, and the other free rank takes the second. Both voices have independent attack grids. For 5+5, `imitate=true` delays the answer one bar and repeats the first two half notes' directed diatonic interval. |

For a tested Chapter 9 example, start with a fixed C major cantus generated at seed 3. Choose ranks 2 and 3 for cantus and first moving voice, partner seed 1 and the default range. Each pairing has a generation, evaluation and saved graph replay check with that reference.

## Verification and boundaries

The default-range planning sweep passed **180/180** in the edition profile. The complete suite passed 913 tests, including 42 edition checks, 26 advanced study checks and 20 historical checks. [Native REAPER acceptance](../output/musical-acceptance.txt) passed all three groups and preserved the project and transport counters.

Run `lua reaform/tests/runner.lua --stackedit` and `lua scripts/check_edition_planning.lua` from the repository root. The [edition tests](../reaform/tests/test_salzer_schachter.lua) independently inspect the five cadences, replay saved graphs and check rejection of incompatible inputs. The planning sweep covers six assignments and six textures per mode/seed batch. These are newly planned cantus lines. The Chapter 9 cases are separate.

The implementation covers selected variants. Crossings and interrupted ties use explicit bars. The 5+5 exercise retains a one-bar delay with optional longer answers. The standalone imitation card permits other delays and transformations. These studies use bounded rhythmic and harmonic vocabularies. The tests establish rule behavior and feasibility. The [Chapter 10 guide](chapter-10-listening.md) maps each analysis to an original exercise and reports listening findings for the historical and earlier studies.
