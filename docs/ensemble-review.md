# Inner voices and musical balance

## Second pass · Instrument selection and balance

[Listen to both versions and the new solos](../output/listening/balanced/index.html). The strongest improvement is the chorale tenor. After auditioning bassoon, French horn and tenor saxophone in both quartets, I chose bassoon. The horn blended into the sustained chords and the saxophone attacks pulled attention away from the other voices. The bassoon lets me follow the long tenor note from 1 to 2.75 seconds, even in mono. The paired canon still merges on simultaneous attacks.

The [revised levels](../output/listening/balanced/levels.tsv) show the chorale tenor gained 1 dB of active RMS. The imitation flute fell 3 dB and the florid flute fell 0.88 dB on average. The high entries are gentler, though they still lead the texture. The fourth-species clarinet gained 0.58 dB overall. The low dip at 2.25 seconds is only slightly clearer. These comparisons include level, pan and timbre changes together.

The optional mix places bassoon 48% left and clarinet 40% right. It shapes long bassoon notes, eases short cello attacks, lifts low clarinet notes and attenuates high woodwind notes and fast flute figures. Six studies (10-03, 08, 09, 10, 15 and 16) stayed byte-identical. The [REAPER log](../output/listening/balanced/playback.txt) covers the 31 revised full mixes. Listening used the rendered files including 22 isolated parts and selected mono folds. The same GM sample and instrument-range limitations apply as below.

Run `py -3.13 scripts/render_ensemble.py --balanced` against the existing event list, then run [the revised REAPER action](../scripts/reaper_balanced.lua) separately. The original commands still produce the first pass. Both render modes reproduced all 53 of their respective WAVs byte for byte.

## First pass · Separate instruments

[Compare the 31 mixes, original previews and 22 inner solos](../output/listening/ensemble/index.html). The biggest improvement was hearing motion continue inside a chord. A sustained line in the same register as a neighboring instrument was still easy to lose.

| Passage | Listening judgment |
| --- | --- |
| [10-17](../output/listening/ensemble/index.html#10-17) and [10-19](../output/listening/ensemble/index.html#10-19) | The upward step changes hands at 2.25 seconds in 10-17. The clarinet makes this clear even in a mono fold. In 10-19 follow the delayed descent starting at 1.125 seconds. The outer attacks still attract attention first. |
| [Paired canon](../output/listening/ensemble/index.html#10-02) and [chorale](../output/listening/ensemble/index.html#chorale) | The viola is hardest to follow. In the chorale it sustains from 1 to 2.75 seconds, then comes back into focus with a short lower turn. Its active RMS is only 0.18 dB above the cello. Similar string color and simultaneous attacks make the parts hard to separate. |
| [Fourth species](../output/listening/ensemble/index.html#species-4) | The clarinet makes the delayed entry and syncopation clear. The octave drop at 2.25 seconds still masks the middle line against the cello. |
| [Imitation](../output/listening/ensemble/index.html#imitation) and [florid species](../output/listening/ensemble/index.html#species-5) | The high flute dominates the last imitative entry and the rapid florid turns. Its active RMS in imitation is 2.28 dB below the clarinet. A meter alone misses this imbalance. |
| [Reduction and foreground](../output/listening/ensemble/index.html#reduction) | The short middle turn is clear. The sustained note beneath the upper ornament recedes. |
| [Range cases](../output/listening/ensemble/index.html#range-1) | F major gives the clearest middle line. The two C major inputs again yield identical mixes. |

For a next listening pass, try a 2 dB flute cut just on the high entries and a contrasting tenor color for the two quartets. A global clarinet boost would overemphasize the upper-register exchanges in 10-12 and 10-20. These are listening recommendations only.

## Method and limits

The [shared program](../scripts/listening_program.lua) regenerated each exercise at 120 bpm. The exporter verified byte identity against all original mono previews before orchestration. The [event list](../output/listening/ensemble/events.tsv) records study, total beats, zero-based channel, start, length, MIDI note and velocity. Instrument assignment follows channel even at crossings.

- A single line stays on cello. Duets add flute. Trios use cello, clarinet and flute. Quartets add viola between cello and clarinet.
- A local sampler uses Windows GM DLS samples with loop RMS normalization, instrument envelopes, fixed trim and modest stereo placement. Cello is centered, viola 38% left, clarinet 31% right and flute 12% left. Clarinet trim is 0 dB and the others are −2 dB. The flute sample extends below concert flute range in some studies. This is a timbre comparison, not a playability test.
- [REAPER playback](../output/listening/ensemble/playback.txt) used SWS at gain 0.15 in a blank instance for all full mixes. Listening used the source WAVs, including separate inner solos and selected stereo and mono comparisons, without recording hardware output. The solos retain their mix levels. Pan, gain and envelopes changed along with timbre, so the review cannot isolate the effect of timbre alone.
- [Levels](../output/listening/ensemble/levels.tsv) show per-part RMS during notes and across the entire clip. All 53 new WAVs matched their baseline durations, with a maximum peak of −5.89 dBFS. Twenty studies have inner parts. Nine duets and two solo lines provide balance and phrasing comparisons only.

To repeat with the existing baseline, run `lua scripts/export_listening.lua` and `py -3.13 scripts/render_ensemble.py` from the repository root on Windows with NumPy installed. Run [the ensemble action](../scripts/reaper_ensemble.lua) in REAPER with SWS and an active device. This replaces the ensemble files and playback log. The original previews stay in place.
