# Musical property reference

Generated from the [version 1 registry](../reaform/rulesets/material_spec.lua). See the [specification](musical-material.md) for ordering, missing values, MIDI preservation and alignment.

Ranges include both endpoints. A minimum alone gives a lower bound. Dependencies name other outputs used in the calculation. Blank dependencies indicate direct event or annotation access.

## Streams

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Material | intrinsic | record / material | metadata | Complete current musical realization including event identities and annotations. |  |
| MIDI | intrinsic | payload / material | hex bytes | Original captured payload where available. Otherwise the current realization as MIDI. |  |

## Pitch

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Pitch | intrinsic | integer / attack | MIDI 0 to 127 | Absolute note number of each attack in stable onset order. |  |
| Pitch class | derived | integer / attack | class 0 to 11 | Absolute note number modulo twelve with C at zero. | Pitch |
| Intervals | derived | integer / transition | semitones -127 to 127 | Signed pitch difference to the next attack. Simultaneous attacks retain source order. | Pitch |
| Contour | derived | integer / transition | direction -1 to 1 | Sign of each successive pitch difference. Zero means repetition. | Intervals |
| Range | derived | integer / pair or empty | MIDI 0 to 127 | Lowest and highest sounding note numbers, inclusive. | Pitch |
| Collection | derived | integer / distinct pitches | MIDI 0 to 127 | Distinct absolute pitches, sorted from low to high. | Pitch |
| Register | derived | integer / attack | octave -1 to 9 | MIDI octave index, with middle C in octave four. | Pitch |
| Spelling | assigned | text / attack | written name | Authored written note name. Empty string means unavailable. |  |
| Scale degrees | assigned | annotation / attack | degree | Explicit tonal degree attached to the note. No key inference. |  |

## Time

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Rhythm | intrinsic | record / attack | beats | Start and sounding length of each note including overlapping notes. | Onsets, Durations |
| Onsets | intrinsic | number / attack | beats | Attack offsets relative to the start of material. |  |
| Durations | intrinsic | number / attack | beats from 0 | Time from each attack to its release. |  |
| Duration | intrinsic | number / material | beats from 0 | Declared length of material including trailing silence. |  |
| Rests | derived | record / silent span | beats | Silent spans inside the material across all voices. | Rhythm, Duration |
| Density | derived | number / material | attacks per beat from 0 | Attack count divided by declared duration. Zero for zero duration. | Onsets, Duration |
| Attack spacing | derived | number / transition | beats from 0 | Time to the next ordered attack. Chord members can have zero spacing. | Onsets |
| Metric position | derived | record / attack | bar and beat | One-based bar and beat under an assigned fixed meter with beat zero as the first downbeat. | Onsets, Meter |

## Expression

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Velocity | intrinsic | integer / attack | MIDI 0 to 127 | Attack velocity. An omitted structured velocity defaults to 90. |  |
| Controllers | intrinsic | record / message | MIDI bytes | Original control change, program, pressure and bend messages in event order. |  |
| Pitch bend | intrinsic | record / message | signed wheel -8192 to 8191 | Channel pitch wheel value centered at zero. No bend range is assumed. |  |
| Aftertouch | intrinsic | record / message | pressure 0 to 127 | Channel or key pressure with timestamp, channel and optional pitch. |  |
| Articulation | derived | number or false / attack | ratio from 0 | Sounding length divided by next attack spacing, using remaining length for the last note. False when undefined. | Attack spacing, Durations, Duration |
| Dynamics | derived | number / attack | fraction 0 to 1 | Velocity divided by 127. This measures attack strength alone. | Velocity |

## Texture

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Channels | intrinsic | integer / attack | channel 0 to 15 | Channel per note. Missing structured channel defaults to zero. |  |
| Vertical sets | derived | record / onset | MIDI 0 to 127 | Sounding pitches including doublings at every distinct attack. | Pitch, Rhythm |
| Polyphony | derived | integer / onset | notes from 0 | Count of sounding notes at each attack after same-time releases. | Vertical sets |
| Vertical intervals | derived | array / onset | semitones 0 to 127 | All pairwise ascending distances within each vertical snapshot. | Vertical sets |
| Voice spacing | derived | array / onset | semitones 0 to 127 | Adjacent gaps after sorting the sounding pitches at each attack. | Vertical sets |
| Voice count | derived | integer / material | voices from 0 | Distinct explicitly identified voices. Unassigned notes are excluded. | Voices |
| Voice motion | derived | record / voice | semitones -127 to 127 | Successive intervals within each explicitly identified voice. | Voices, Pitch |
| Voices | assigned | record / voice | attack indices | Note membership by authored voice identity, independent of channel. |  |

## Structure

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Phrases | assigned | annotation / structure | beat spans or points | Authored phrase records in document order. |  |
| Sections | assigned | annotation / structure | beat spans or points | Authored section records in document order. |  |
| Anchors | assigned | annotation / structure | beat spans or points | Named structural points supplied by the author or provider. |  |
| Groups | assigned | annotation / structure | beat spans or points | Explicit musical groupings, independent of visual workbench containers. |  |
| Boundaries | assigned | annotation / structure | beat spans or points | Declared structural divisions. |  |
| Ties | assigned | annotation / attack | notation | Explicit continuation markings, independent of sounding duration. |  |
| Tuplets | assigned | annotation / attack | notation | Explicit rhythmic grouping ratios. Timing alone never implies a tuplet. |  |

## Context

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Context | assigned | record / material | metadata | Compatibility view of assigned key, tempo, meter, instrument and harmony. | Key, Harmony, Tempo, Meter, Instrument |
| Key | assigned | annotation / material | assigned metadata | Assigned key signature or tonal context. |  |
| Harmony | assigned | annotation / material | assigned metadata | Assigned harmonic annotations, including supplied chord functions. |  |
| Meter | assigned | annotation / material | assigned metadata | Assigned meter. Metric calculations accept a positive numerator and denominator. |  |
| Tempo | assigned | annotation / material | BPM | Assigned tempo metadata. |  |
| Instrument | assigned | annotation / material | assigned metadata | Assigned instrument description. |  |
| Provenance | assigned | record / material | metadata | Available source identity and derivation annotations. |  |

## Analysis

| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Interpretations | interpreted | record / material | metadata | Named analytical readings kept separate from assigned facts. |  |
