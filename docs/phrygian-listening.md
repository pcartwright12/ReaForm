# Chapter 9 · Phrygian listening review

[Open the comparison player](../output/phrygian-listening/index.html) · [REAPER project](../output/phrygian-listening/Review.rpp) · [Take manifest](../output/phrygian-listening/key.tsv) · [Listening notes](../scripts/phrygian_review.tsv)

The 30 placements produced 45 five-second mixes. Nine keep the original melody and limits, 21 use new cantus plans, and 15 of those 21 also have verified wider-range alternatives for the original melody. Cases 05, 11 and 12 already use a lower bound of 34 in their new plans. This comparison changes melody and voicing together, so it cannot isolate range as the cause of a preference.

| Preferred take | Cases |
| --- | --- |
| New cantus | 01, 05, 11, 17, 18, 23, 24, 25, 30 |
| Original with wider limits | 02, 13, 14, 19, 26, 29 |

**Clarity at the close.** In 05, 17 and 18 the expanded cello and clarinet end on MIDI 36 and 39 against 60 in the flute. That low third tends to sound like a single heavy attack. The new plans lift the lower pair an octave, keeping the upper C. For a direct comparison, play [05 new](../output/phrygian-listening/05-joint.wav) and [05 expanded](../output/phrygian-listening/05-expanded.wav).

**Balance in motion.** The quick clarinet often comes forward, especially in 07 and 20. The sustained inner cantus can recede in 09 and 21. A wider upper range can help separate the winds. In [19 new](../output/phrygian-listening/19-joint.wav) the two lower lines meet at the close, while [19 expanded](../output/phrygian-listening/19-expanded.wav) ends with the voices on three distinct pitches. I would keep the current balance for comparison and choose the take by ear.

**Method.** I listened to REAPER-rendered audio in groups, with mono listening copies and selected stereo rechecks. REAPER also previewed the stereo files via SWS at gain 0.15. The [preview log](../output/phrygian-listening/playback.txt) measures progress. Listening used the render files directly, without recording the speaker output. The [levels](../output/phrygian-listening/levels.tsv) are stem RMS measurements. The sample colors are fixed by rank at 120 BPM, with cello low, clarinet middle and flute high. Extreme pitches extend beyond ordinary acoustic ranges. Treat these as line-identification timbres. The review assesses clarity under this mix, without certifying instrumental playability.

## Reproduce locally

Run scripts/phrygian_listening.lua from the repository root with Lua 5.4 and the output/phrygian-listening folder present. Run scripts/render_ensemble.py --phrygian and scripts/phrygian_project.py with Python and NumPy on Windows. Render Review.rpp to FullMix.wav in REAPER at 32 kHz stereo PCM16. After rendering, run scripts/phrygian_project.py --split and scripts/phrygian_report.py. Run scripts/reaper_phrygian.lua in a fresh REAPER project with SWS for the sequential previews. The player uses relative links to the local WAVs.
