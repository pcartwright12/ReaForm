# Relationship Studio

Open ReaForm Composition. Under **Generate**, choose **Harmony network** or **Structural duet**. The graph shows a single generator for each network. Select it and use **Card** and **Link** in the inspector to navigate its members. **Solve and apply network** checks your draft before dispatching a configuration change. **Discard network draft** returns to the recipe on the card. Save the composition for future sessions.

Each network is one unit in the existing composition graph. Dependencies inside it can run backwards in musical time or act in both directions. Connections between workbench nodes still follow the graph's existing cycle checks. The card's visual position has no effect on playback time. Compatible inputs from other graph nodes propagate according to the connection's update mode.

## A. A dominant that follows its target

1. Select **Harmony network**. The starting progression is D7, G major, C major. Check the realized pitches for each card in the inspector. Pitch classes start at C = 0. Voicings use absolute MIDI pitch numbers.
2. Choose **xyz**, set Root to 9 and Quality to minor. Leave both locks on and Voicing unlocked. Apply. Select **previous** to see root 4, E7. **following** remains C major. The dominant link points from the target to its dependent, even though the dependent sounds first.
3. Choose **following** and enter `60 64 67 72` as its voicing. Lock voicing and apply. Check how **xyz** moves. Both ends can move when free. The leading preference minimizes total absolute semitone travel across four ordered voices. It does not prescribe textbook part writing.
4. Return to the original example on a fresh card. Unlock the root on **xyz**. Select **idea**, enter `65 69 72`, then apply. The implied harmony favors F major. Increase the weight of **evidence** to penalize each pitch outside the chord more heavily. The motif supplies evidence and is silent in this realization.
5. To test a conflict, lock **previous** to D while **xyz** is locked to A minor. Solve again. The draft stays available for correction. Release the root of **previous** or revise the relationship.

Use **Duplicate card** for another harmony. Its Start beat is editable. Coincident starts sound together. **Duplicate link** creates a relationship you can retarget using **From** and **To**. Disable a link to remove its influence. A root or voicing field on an unlocked card supplies a candidate or starting value. **Current result** reports the committed output. **Keep realized voicing** copies that voicing and locks it in the draft.

The current harmony package has major, minor and dominant seventh identities. It enumerates four-note voicings in a bounded register, including inversions. Each harmony lasts four beats. An arbitrary locked voicing outside that candidate set will conflict even if musically valid. Search stops at its assignment budget and reports that separately from an exhausted domain. Diagnostics list rejected relationships, not a proven minimum conflict set.

## B. Elaborate a structural duet

1. Create **Structural duet**. Select **structure** in Layer and apply. Play the generated cantus and first-species partner. The profile and two seeds control the underlying lines.
2. Choose **surface**. M1 and M2 alternate on the cantus. M3 and M4 alternate on the partner. Choose a motif to edit its pitches and relative spans. Use one positive span per pitch. Each cell stretches to the underlying structural duration.
3. Choose a structural card to set its anchor to first, last, peak or trough. ReaForm transposes each motif to put the specified note on the structural pitch. At each position it tries alternative motif pairs until all simultaneous notes satisfy Minimum gap in semitones. A gap of zero permits unisons and rejects crossings.
4. Play the surface or choose solo 1 or 2. Use **Edit rules** to customize the individual structural generators. The surface is independently checked for anchor recovery, contiguous cell timing and vertical spacing. It does not inherit a requirement to be first species.
5. For a live motif, connect the output of a monophonic source to the network. Add more sources in the same way. Select a distinct destination motif for each input. A linked source overrides its local motif when the network runs. **Copy graph line into motif** takes a detached snapshot. Choose a ready line of 1 to 64 attacks. The extraction uses time between attacks and the remaining duration for the last span. Rests and articulations are not separate motif properties.
6. **Generate twelve-tone source** generates a row. **Distribute attacks evenly** spreads a motif over an integer pulse grid while retaining its pitch sequence.

## Explore and reuse

- **Find distinct takes** tries eight rotations or voicing orders and returns up to four distinct event streams. Equal-cost harmonizations can differ. If only one solution appears, change the motif pool or free a voicing. Lower harmony cost means less weighted movement or fewer implication misses.
- Set First and Last to 3 and 5 to vary only those structural positions. Numbers start at one. The duet preserves other cells. Harmony exploration locks other chord identities and voicings in start order. **Use take in draft** stages a result. Apply it to commit. For a duet, use **Release passage locks** before changing underlying pitches that would conflict with frozen cells.
- **Relationship presets** stores named revisions of the internal cards and links on the card. Apply and save the project. A matching generator in the same document can recall the revision. Seeds, external mappings, frozen positions and performance plans are separate. Loading a template resets mappings and passage locks.
- **Ruleset Studio** can combine two measurements per custom condition. AND requires both tests, OR requires either, and UNLESS means the first must hold and the second must be false. Conditions are evaluated per position. Existing presets without a second condition keep their original meaning.
- **Form and orchestration** places beat ranges in order, clipping notes at boundaries. Start at beat zero. End zero uses the end of the material. Append ranges to create A-B-A. Route each part to a MIDI channel and set initial and final velocity for a linear ramp sampled at note starts. Assign instruments to those channels in REAPER.

## Verification and limits

Run the Lua suite with `reaform/tests/runner.lua --stackedit`. The network suite exercises both examples, a nonmusical cyclic constraint system, invalid assignments, compound rules, document replay, upstream edits and partial regeneration. Native checks in `scripts/reaper_network_check.lua` require the dedicated empty `output/network-fixture.rpp` in a separate REAPER instance. The check creates a track and test item, verifies the transaction against MIDI notes, checks rejection of stale writes and restores the original item. It leaves the test project unsaved.

The core accepts trusted type descriptors, enumerated candidate domains and binary cost or rejection functions. Music-specific interpretation is in the ruleset packages. The present UI edits provided relationship types through selectors. Authoring new solver functions requires package code. The duet uses paired local choices with structural verification. It does not optimize every ornament across a complete composition. The native check covers MIDI data, not a listening assessment, external instruments, or every live monitoring and action configuration.
