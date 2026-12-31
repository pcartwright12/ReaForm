# Transform controls

Select a Transform card in Composition Graph. Apply the technique's own settings first. Open **Transform controls**, edit the sections you need, and click **Apply transform controls**. The resulting recipe is recorded with the composition. **Remove transform controls** also disconnects the morph target. Closing the panel only hides it.

## Try a selective inversion

1. Select a melody and add **Transform → Core transformations → Invert**. Set the axis to MIDI pitch 60 and apply the change.
2. Open **Transform controls**. Set **Strength** to 0%, **Probability per note** to 70% and **Iterations** to 1.
3. Enable **Select notes** and enter 61 for **Lowest MIDI pitch**. The lower bound is inclusive.
4. Enable **Apply conditionally**. Choose **Weak beats**, a pulse of 1 quarter note and 4 pulses per bar.
5. Enable **Preserve properties**. Check **Onsets**, **Note lengths** and **Note count**.
6. Enable **Vary over time**. Set final strength to 100% and final probability to 70%. Set the ramp to run from beat 0 through beat 32 with a linear curve.
7. Click **Apply transform controls**. Eligible notes on pulses 2, 3 and 4 of each four-pulse bar have a repeatable 70% chance of moving toward the inversion. The effect reaches full strength after eight bars. Change the seed to try a different distribution.

The metric grid starts at the beginning of the material. It uses your pulse and bar settings, independently of REAPER's tempo and meter map. Enter beat positions in quarter notes starting at zero.

## Eight mechanisms

| Control | Behavior |
| --- | --- |
| Select notes | Combine inclusive pitch and velocity bounds, a time window, MIDI channel and voice ID. The start is inclusive and the end is exclusive. End 0 means no upper limit. Channel 0 and a blank voice select all. |
| Strength | 0% returns the primary material. 100% uses the transformed result. Intermediate amounts interpolate pitch, onset, length and velocity. MIDI pitch and velocity round to whole values. |
| Probability per note | Each note gets a deterministic draw from the seed, note index and iteration. Attacks and releases stay paired. Changing the seed changes the draws. |
| Vary over time | Ramp strength, probability and optionally one numeric technique setting. The setting starts at the applied value. Choose its end value and a linear, smooth or stepped curve. A zero end beat means the clip end. |
| Preserve properties | Keep the original pitch, onset, length, velocity, channel, number of notes or non-note MIDI messages. To retain the complete rhythm, preserve onsets, lengths and note count together. |
| Apply conditionally | Require a minimum note count for the passage. Choose a musical test for each note. Strong means the first pulse of a bar, weak means other whole pulses, and off beats are between pulses. Rising, falling and repeated pitch compare consecutive notes in onset order. Chord and single attack count simultaneous notes. Selected in MIDI reads the captured selection. |
| Iterations | Feed the result back as the primary input for 1–32 passes. Other inputs remain fixed. Filters are evaluated again on each pass. Repeating a transposition of two semitones three times gives six semitones at full strength. |
| Morph toward another transform | Blend the result toward a second live transformation in the same workspace. Set initial and final target mix. 0% uses this card and 100% uses the other branch. A separate colored connection enters near the bottom of the card. |

Strength and probability vary continuously at event times. A technique parameter is sampled at distinct event times for short passages and in up to 16 steps for dense passages. The stepped curve switches halfway through the ramp. Pitch-related settings such as scale steps are evaluated by the technique at the sampled values. A technique without a numeric setting still has the strength and probability ramps. Disconnect a numeric velocity envelope before ramping the same percentage.

## Morph between two results

Create **Transpose** and **Invert** as parallel branches from one Source. Set Transpose to +12 semitones and Invert to axis 60. On Transpose choose **Transform controls → Morph toward another transform → Invert**. Set the target mix from 0% to 100% over eight beats. A repeated middle C starts at 72, reaches 66 halfway through and arrives at 60 on beat eight. Changing the inversion axis updates the blend automatically.

The target must be another Transform in the same workspace. Downstream cards are excluded to prevent feedback cycles. Use iterations for feedback. A morph wire is separate from the card's regular inputs. To disconnect it without removing other controls, select **None** and apply.

## How the result is built

- The primary material is the Material port, the Rhythm port for property composition, or the first ordered input for layering and sequencing. A network with no external input starts from silence. For network feedback, the highest pitch at each distinct attack forms the new motif, subject to the network's motif limits.
- Each pass runs the technique using its full musical context, evaluates parameter changes, blends toward the morph target, then applies the note filters, probability, strength and preservation rules. A technique can still report a conflict if its full input is invalid. The composition event limit still applies.
- Related notes are paired by event identity or source identity where available. Independent morph branches and fully regenerated passages pair by onset order. Ties follow event order. Additional or removed notes fade by velocity between the endpoints. Preserve note count to suppress additions and retain unmatched originals.
- Discrete properties such as channel switch at 50%. Matching CC and bend values interpolate. Unmatched messages switch at 50%, with generated pedal releases and bend resets retained. Use **Preserve properties → Other MIDI messages** to retain source controllers.
- Locks protect the original notes. Use the Unlock transformation to clear them. For edited output connect **Material**. **Connect MIDI unchanged** uses the retained original payload when available.
