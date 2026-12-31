# Generic cards in ReaForm

Open Composition Graph in the Composition workbench. The left library has a Generate selector, an Operation selector and the existing named shortcuts. The right inspector shows settings for the selected card. A named generator shortcut and the same choice under Generate use the same recipe defaults.

## Try a cantus and a second-species partner

1. Under Generate choose **Cantus firmus** and **+ Generate**. The card starts at seed 3. Play the result.
2. Choose **Second species**. Leave **Use selected input** off and press **+ Generate**. The card now asks for a **Cantus firmus**. Until you connect one, there is no partner to play.
3. Choose **Connect Cantus firmus** in the inspector and pick the first card. Alternatively click its output and the new card's input. The input needs one melodic line. Its original generator can be different. A particular line may still fail the musical checks.
4. Play the new card. It supplies only the partner. Choose **Layer Parts** and connect both lines to hear the complete exercise.
5. To start with the reference already connected, select the source first and enable **Use selected input** or click the named **Second species** shortcut.

## Customize the result

**Ruleset** selects the musical process. The profile sets the textbook interpretation where supported. The preset menu under Ruleset Studio lists personal revisions for the selected process. Choose one to stage its overrides, or choose the built-in defaults or saved card rules. **Configure rules** opens the detailed editor, including custom conditions and A/B previews. **Generate with settings** commits the draft. Save a personal revision before navigating away if you want to reuse uncommitted edits.

On a network use the relationship editor and its own presets. On Structural duet use **Edit rules** for the individual structural generators.

## Change the generator on an existing card

Choose a different ruleset in the inspector. Read the proposed input names, update modes and output type. If an input is required, keep or restore the existing source or select a replacement. **Cancel change** leaves the graph alone. **Apply ruleset change** runs the proposed recipe. A failed realization keeps the earlier revision. A successful switch can propagate to automatic dependents and writable MIDI links.

The card retains its identity, custom name, constraints and outgoing connections. ReaForm remembers committed settings for each visited generator. A switch to a generator with no inputs stores the earlier input group on the card. Return to the earlier generator to recover it. A network with a saved motif group restores that group together, in order. Keep the original sources available. Removing a source or moving it out of the workspace can prevent restoration. Use History to recover an earlier whole composition.

## Other operations

See the [six-card workbench](six-card-workbench.md) for current menus. Select a family and technique, then press the corresponding plus button.

| Operation | Example | Result |
| --- | --- | --- |
| Transform | Select a melody and choose Augment | A source-linked transformation starting at twice the duration. Edit the settings in Selection. |
| Transform | Choose Pitch + Rhythm, optionally with Dynamics | The selected source supplies pitch. Connect the named ports for timing and optional velocity. |
| Generate or Transform | Choose Harmony network or Structural duet | An editable network generator. See [Relationship Studio](relational-networks.md) for the two walkthroughs. |
| Analyze | Select a candidate and choose its ruleset | A score, verdict and available findings. The candidate's notes pass through unchanged even when a check fails. |

For ruleset evaluation under **Analyze**, a matching generator supplies its saved parameters and policy at creation. Other sources start with the chosen ruleset's defaults. Connect the separate reference if requested. For example, route the Second species output to Candidate and the original cantus to Cantus firmus. Use **Evaluate with settings** to reassess after editing. A ready result means the evaluation ran. Check the verdict separately. The candidate follows its connection. Later changes to the generator's policy do not replace the evaluator's saved settings.

## Compatibility

Existing cards use their saved operation keys, settings and edge formats. Opening them requires no migration. Save a separate copy before opening a document with new Evaluate cards or unconnected generators in older builds. The [complete guide](ReaForm-Complete-Guide.pdf) covers generator selection and switching on pages 25–27. Named shortcuts remain available.

The card catalog describes the currently supported roles. It does not add hypothetical contour or rhythm inputs to providers that cannot consume them. New musical policies belong in ruleset packages. The core runs the installed provider and checks generic graph contracts.
