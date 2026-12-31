# Ruleset Studio

Open a generator card in the composition workbench and enable **Configure rules** under **Ruleset Studio**. Each edit starts in a draft. Save the draft before switching cards or navigating history if you want to keep it. **Generate with settings** commits the current settings to the card. **Regenerate with next seed** also commits the settings and increments the seed.

## Try a personal variation

1. Select a Cantus firmus card. In **Rules**, search for `step`. Enable **Custom threshold**, set the limit to 3 semitones and set the preference weight to 2. This rewards motion up to a minor third.
2. In **New condition**, enter `ceiling`, choose **Pitch (MIDI)**, select `<=`, enter 64 and choose **preference**. Click **Add condition**. Events above E4 can still occur. Choose **error** instead to require this ceiling, which can make a solution impossible.
3. Under **Compare**, click **Generate A and B previews**. A starts with the card rules. B uses the draft. Both use the current inspector settings, seed and incoming source, including any pinned revision. **Capture draft as A** lets you compare two edits. Changes to the inputs invalidate the displayed comparison.
4. Each take must pass its own rules. The displayed totals, per-rule scores and miss counts evaluate both takes under B. A may fail that test. **Play A** and **Play B** use SWS preview and play the generator output. A separate source voice stays separate. A search can produce the same take for both policies.
5. Under **Presets**, give the draft a name and click **Save new revision**. This saves even if you have not applied it to the card. **Restore card rules** discards draft edits. **Use built-in defaults** clears overrides in the draft.

## What can change

| Level | Effect at each position |
| --- | --- |
| error | A violation rejects the candidate. |
| warning | A violation subtracts the weight. |
| preference | A match adds the weight. |
| info | A violation is reported without changing the score. |
| off | The check is skipped. |

Providers expose selected numeric thresholds. Current controls include step size, the leap that triggers reversal, spacing against a reference and appearances per pitch. Resetting the recurrence threshold restores a length-dependent default. Other checks can change level or weight. Structural choices such as available pitches, rhythm grids and fixed templates still bound the search. The exact joint planner requires unmodified policies. Edited paired exercises use the ordinary search without the exact fallback. An unsuccessful search need not prove impossibility.

Add up to 32 named conditions using letters, digits, hyphens and underscores. Each compares a measurement with an integer using `<=`, `>=`, `=` or `!=`. Built-in measurements include MIDI pitch, pitch class, absolute distance, signed change and, for multiple voices, adjacent spacing. The rule tests every sounding value at each grid position, including sustained notes. Changes use consecutive positions in the same voice. Missing comparisons pass. A violation in any voice counts once at that position. These controls cannot introduce arbitrary code or new generation algorithms.

## Presets and blends

- Each generator and name has its own revision history. Reuse a name for the next revision or change the name to fork. Use **Load into draft** to replace the current overrides from a matching generator. Saved recipes carry their own settings. Changes to the library leave old cards intact.
- Presets store overrides only. Seed, profile, key, ranges, source and other settings come from the receiving card. Unchanged rules inherit that provider's defaults. The library lives under **ReaForm/Ruleset Studio** in the REAPER resource directory.
- **Export selected revision** takes a new JSON path. **Import as new revision** validates data and saves a local revision. Use **Refresh presets** after external changes. The importer accepts the version 1 `reaform.rules` format up to 256 KiB and rejects unsupported fields and settings.
- Pick a donor in **Presets**, open **Blend** and check the edits to copy. Different generators can share explicitly compatible rules and measurements. Review skipped IDs and the proposed changes before **Use mix in draft**.
- **Blend numeric settings** interpolates weights and compatible thresholds. Integer results round to the nearest integer, with ties toward the greater value. Soft rules can fade to or from zero. Hard levels, unmatched custom conditions and other discrete changes switch at 50%. At 0% the draft stays intact. At 100% selected edits take the donor values. With the same generator you can also select a donor default to clear an override.

## Implementation and checks

The UI and preset operations read provider descriptors. The adapter in `reaform/rulesets/compile.lua` builds temporary specifications for generation and evaluation. Providers supply measurements, optional threshold metadata and compatibility identifiers. The core engine receives ordinary rules. No preset files or REAPER API are needed for replay.

Run `.tools\lua-5.4.0\lua54.exe reaform/tests/runner.lua --stackedit` from the repository root. For a native smoke test, run `scripts/reaper_studio.lua` in a dedicated blank REAPER instance with ReaImGui and SWS installed and an existing `output` directory. It uses isolated fixture revisions in `output/studio-fixtures`, starts both previews at zero gain and writes `output/studio-native.txt`.
