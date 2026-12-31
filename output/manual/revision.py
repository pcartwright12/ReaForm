from reportlab.pdfgen.canvas import Canvas
from reportlab.pdfbase import pdfmetrics as fm
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor
from PIL import Image
from pathlib import Path
import re
for f in ('calibri','calibrib','georgia'):
 fm.registerFont(TTFont(f,'C:/Windows/Fonts/'+f+'.ttf'))
R,B,G='calibri','calibrib','georgia'
ink,teal,mut,light,amber,white='#142D38','#006D66','#425E69','#E5F2EE','#FFCA75','#FFFFFF'
pages=[]
def chapter(name):
 global sec
 sec=name
def add(title,sub,body,tip='',img=None):
 pages.append((sec,title,sub,[s.split('|') for s in body.strip().splitlines()],tip,img))
def side(f,a,b,d):
 return f,(1130,60,1480,910),[(1410,a),(1410,b),(1410,d)]
chapter('Start here')
add('Which path fits your project?', 'Choose your starting material. The page numbers take you to the first practical step.',"""
Learn the workbench|Install and open the offline example (p. 4). Follow the first duet on p. 7. Use the contents to return to any task.
Develop an idea|Enter a sketch or capture an item (p. 8). Transform its timing or combine its pitches with another rhythm. Publish anything you want to reuse.
Write a study|Choose the generator by the voices you already have (p. 13). Set the policy before planning a partner. For a personal style, go to Ruleset Studio (p. 19).
Link musical decisions|Start with a chord that controls its own dominant or fit four motifs over a two-part skeleton. Both projects begin in Relationship Studio (p. 25).
Finish a piece|Arrange reusable material (p. 33), review versions, then connect to project MIDI (p. 39). Keep the composition document and the REAPER project together.
""","Click a heading on the contents page. Every interior page has a return link in the footer.")
add('Install and open ReaForm','Use the Composition entry for the workflows in this book. See the separate tools near the end.',"""
Required files|Keep the ReaForm folder intact. Install ReaImGui 0.10 in REAPER. Place stackedit_reaimgui beside ReaForm with lua/mermaid_reaimgui.lua inside that checkout.
Another location|Set REAFORM_STACKEDIT_ROOT to the folder containing the dependency's lua directory. Restart REAPER after changing the environment.
Load the script|In REAPER choose Actions > Show action list > New action > Load ReaScript. Browse to ReaForm/reaper/composition_main.lua. Select the loaded action and run it.
Try without saving|Load reaper/graph_preview.lua the same way for an isolated example. It has no native links and does not save the composition on close. Return to Composition for work you intend to keep.
Optional components|Install SWS with CF_Preview for direct audition. Load a renderer-enabled ScoreWright SDK v1 for staff previews. The piano roll works without ScoreWright.
""","The title version is local to each installation. Restart the script after updating its files.")
add('Start a document you can reopen','The composition stores how your music is built. The REAPER project stores the host session.',"""
Choose a host|Choose Open / Setup or Project / Setup. Stay offline for the examples. A reopened document can restore Linked mode with monitoring off.
Use a distinct path|The initial file is composition_state_session.json beside main.lua. Enter a new writable JSON path for your project. Keep the original when experimenting.
Save and check|Save, then reopen that path in Composition. Check the expected cards and host before editing. Save your .RPP separately if working with MIDI.
""","An existing file restores its own material. Use graph_preview.lua to see a fresh example.",('setup',(0,27,1095,245),[(187,132),(251,193),(166,222)]))
add('Read the workbench','Open Composition Graph. Screens in this edition use REAPER Default 5 Dark and Calibri 13.',"""
Library|Search on the left. Clear the filter to see all groups. Select the intended input before choosing a source-dependent operation.
Graph|A card shows a result, duration and state. Wires show dependencies. Drag the background to pan, scroll to zoom or use Fit Graph and the overview.
Inspector|Click a card for Selection and its settings. Expand Connections for inputs or MIDI Links for project items. Scroll inside this panel to reach additional tools.
""","Layout follows your REAPER theme. At low zoom use the inspector for controls.",('graph',(0,0,1430,905),[(173,106),(713,425),(1347,163)]))
add('First project   /   A two-part study','On a fresh graph, search for Cantus firmus under Generate. Select it and wait for a ready card.',"""
Add the partner|Keep the cantus selected. Choose First species. For a repeatable starting point use seed 3 on the cantus and 1 on the partner, with matching tonic and mode.
Read the wire|The cantus supplies the reference pitches. Play the source, then its dependent. The First species result contains only the new voice.
Hear both lines|Select a line, create a Layer and connect the other output to the layer input. Play the layer. Both lines should enter on the same time axis. Save your document.
""","If a line is missing, inspect the layer's two inputs. The species card alone plays just one part.",('basic',(0,345,1075,621),[(182,389),(658,504),(853,451)]))
chapter('Material & connections')
add('Choose a source','Choose by who should control the next edit. Open Inspector > Add / Gather for source tools.',"""
New sketch|Create an unlinked source. In Stage use Add Note To Sketch with pitch, start, length, velocity and channel. Start at beat 0 with pitch 60, length 1, velocity 80 and channel 1.
Duration|Add a second note at beat 1. The sketch grows as needed. Use Update Sketch Length for a longer tail. Edit Source Data accepts full material JSON for advanced edits.
Existing MIDI|In Linked mode select the intended MIDI item in REAPER and capture it as a source. This creates a read-only input link. Edit notes in REAPER, then capture changes (p. 40).
Independent copy|Copy a realization to begin a separate branch of musical development. Future edits to the old material do not propagate to the copy.
Generated source|Choose a generator that creates its own material. Retain the recipe to explore new seeds. Save an independent take before changing a result you want to keep.
""","Give each source a musical name. Reserve version names for History so the graph stays readable.")
add('Connect and organize cards','Wires carry material or selected outputs. Screen position only affects the drawing.',"""
Make a connection|Click a white output and then the destination input. Alternatively use Select / Connect. Check Connections to confirm the source and destination. A circular dependency is rejected.
Layer|Add inputs to a parallel group for simultaneous playback. The longest input sets the total duration. A short part falls silent when it ends.
Sequence|Order inputs in Connections. Included durations add together. Use omission to skip an input, or add silence around the input when the next entry should shift.
Update policy|Automatic follows changes. Manual holds a result until you run the dependent. Pinned reads a particular revision even after its source changes. Check the policy if edits seem to stop.
Nested work|Double-click a phrase or section, or use Open Graph. Follow the breadcrumbs back out. New local cards retain their group membership. Dragging a card does not rewire it.
""","For two-way influence inside one generator, use a network (p. 25). The outer graph stays acyclic.")
add('Transform a phrase','Open the Composition workspace in Evening Sketch and follow the two paths from Opening motif.',"""
Start with eight beats|Select the source before choosing an operation. A transformation stores settings relative to this input. Changing transpose from +3 to +5 gives +5 overall.
Follow each path|The upper branch stretches eight beats to 24. The lower branch inverts and repeats to 16. The phrase layers them, so it lasts 24 beats.
Change the ratio|Edit the selected card in the inspector. Auto update queues the rebuild. With it off, use Apply Changes or Revert. Bypass retains settings. Reset clears them.
""","Two 24-beat sections make the 48-beat piece. Follow the wires to see what a change affects.",('transform',(251,329,1418,655),[(413,496),(594,427),(1342,405)]))
add('Publish and combine material','Use the Motifs and Phrases workspaces to share results without copying notes between tabs.',"""
Find the example|Fresh sessions open on Motifs. Older material stays in Composition. If Motifs and Phrases are empty, Add Motifs + Phrases example adds both in one revision.
Publish|Select a result, choose Define Material, name it and click Publish to library. Select a property in Publish output to expose it on the reference. Use Connect published to send it. The full material remains available.
Reference|Open Phrases, Sections or a new tab made with +. Click the name in Published Material. Open definition follows the reference back. Show reference travels forward.
Pitch + Rhythm|Select Motif A, choose Transform > Pitch + Rhythm and connect Motif B to Rhythm. Rhythm supplies timing, rests, lengths and default velocity. Pitch and optional Dynamics cycle by onset. Each chord note consumes an entry, in event order for ties.
Choose independence|Linked follows the definition. Pinned holds a revision. Make independent copy turns this reference into an editable source and preserves its outgoing connections.
""","Try changing just Motif B. A linked Phrase A should change its timing while retaining A's pitch order.")
add('See and hear a result','Choose the check that answers your question. Visual previews show an excerpt of the result.',"""
Piano Roll|Switch near Fit Graph. Read time horizontally and semitones vertically. Each card fits its own register. Compare actual pitch numbers before judging a jump between cards.
Notation|Staff previews assume C major and 4/4, select clef by average pitch and close small release gaps for quantization. Both views show at most 64 notes in the first eight beats.
Play or Loop|Click a ready card's control or use the inspector. Space in the focused graph plays the selection or stops playback. Stop Preview ends an audition. Another audition replaces it.
Preview sound|SWS plays a temporary mono synth rendering at the starting project tempo. Long textures can take time to prepare. Tempo changes, controllers and track effects are omitted.
Project sound|For actual instruments, automation and surrounding parts use Listen in REAPER on an up-to-date linked item. See p. 41 for the transport workflow.
""","Editing a looping result restarts its preview. Changing display mode leaves the music untouched.")
chapter('Generators & studies')
add('Choose a generator','Search Generate by name. Choose by the input you have and the result you want.',"""
Start without a line|Twelve-tone row produces an ordering of the twelve pitch classes. Cantus firmus produces a reference melody. SATB chorale starts from a chord list.
Add one voice|First through Fifth species each return the new part against a reference. Three against one gives three attacks against a structural note. Layer the reference back in to hear both.
Build three voices|Combined species returns the whole texture. Choose one moving line or a supported pair. Avoid layering another copy of the cantus over this result.
Develop a melody|Imitative counterpoint treats its opening as a subject. Prolonged counterpoint elaborates a framework. Harmonize soprano retains the supplied tune.
Study a technique|Historical voice leading builds a standalone study of a Chapter 10 example. Inspect the written pitches and figures alongside the sounding result.
Coordinate cards|Harmony network solves related chord choices. Structural duet maps motifs onto two generated lines. Both expose an internal editor (pp. 25-32).
""","For a simple pitch experiment, publish a twelve-tone row as the Pitch source for Pitch + Rhythm (p. 11).")
add('Control and compare a recipe','A recipe records the choices behind a realization. A seed selects a repeatable search path.',"""
Pick a profile|New cantus and species cards start on Textbook v1. Choose Salzer & Schachter (1989) for the edition exercises. Older unversioned cards retain their policy. Match the profile on connected studies.
Set the task|Choose tonic, mode, length where available, placement, limits and rhythm. Generate with settings commits the recipe. Examine status before running dependent cards.
Inspect the music|Show written pitches and figures reveals spelling and annotations. Evaluate current take checks the actual events against the recipe. Read the position and voice of a failure before editing.
Keep an alternative|Use Keep independent take, then reselect the generator. Regenerate with next seed commits settings and advances the seed. A different seed can still return the same music.
Compare another result|Choose the saved take to score it under the current settings. Hold the source constant for a fair test. Use Ruleset Studio Compare for two policies evaluated under a shared draft.
""","Study profiles implement selected exercises. A passing result alone cannot establish stylistic or musical quality.")
add('Plan a two-part exercise','Use a single cantus as the reference. Decide whether its notes may change before you plan.',"""
First species|Start note against note. Set the partner above or below the cantus. Check the beginning and close, then inspect the interval figures for each successive pair.
Second and third|Use Second for two attacks per structural span and Third for four in the regular pattern. Choose Three against one for a triple division. Openings and cadences may change the count.
Fourth species|On a new cantus enable Plan for fourth species and Generate with settings. Add Fourth species with the same key, mode and placement. Check ties, preparation and resolution.
Fifth species|Choose a florid rhythm setting. Inspect the available figures and how the shorter attacks lead into long notes. Keep the same reference while comparing rhythmic versions.
Fixed reference|Keep the original line selected and change only the partner settings you intend to test. Some lines admit no partner under a particular policy. See p. 17 before widening a range.
""","For planned exercises use partner seed 1. To hear the complete exercise, follow the Layer step on p. 7.")
add('Plan three voices','Ranks run from low to high. Start with a new Cantus firmus and enable Plan for three voices.',"""
Assign the ranks|Give the cantus and moving line distinct ranks. For example, cantus 2 and moving 3 put the reference in the middle. The remaining rank belongs to the other part.
Choose the texture|Use a single moving voice with support, or choose the 1989 profile and Two moving voices (chapter 9). Supported pairs are 2+2, 2+3, 2+4, 3+4 and 5+5. The first number goes to the moving rank.
Plan the reference|Set cadence direction, limits, rhythmic choices and any pair interaction options. Generate the cantus. If it can change, joint planning may recover a difficult combination (p. 17).
Realize the study|Select the cantus and add Combined species. Mirror the planning settings, including ranks, tonic, mode and pair. Set seed 1 and generate. Listen to this card on its own.
Extend a 5+5 answer|Choose Imitate after one bar and Extend imitation. Pick type and length on both cards. Try a two-bar diatonic answer with ranks 2 and 3. Leave extension off for the one-bar version.
""","If editing the rules, keep a copy of the original study. Customized policies can change the available search.")
add('Recover a difficult placement','Preserve a reference take first. Choose the route that protects your most important musical constraint.',"""
Keep the register|If the cantus may change, use automatic cadence direction and a compatible plan. For default non-imitative Chapter 9 pairs try Search cantus and both lines together. Allow extra time.
Keep the melody|Look for a verified minimum range suggestion. The inspector checks lower, upper and split expansions up to 12 added semitones total. Read both endpoints, edit them yourself and regenerate.
Keep both|Inspect the available rhythm alternatives for the pair. Change one setting at a time and match the planner when applicable. Listen for changes in entry, sustained notes and cadence.
Check the mode|For a Phrygian exercise in the 1989 profile, try the optional Phrygian cadence on both cards. This changes the cadential treatment and needs a fresh evaluation.
Interpret failure|No suggestion means no verified edit was returned within the check. A search limit leaves feasibility open. In the 180-case Chapter 9 study, 79 passed unchanged and 101 required an alternative.
""","The 180 results concern specific test inputs. They do not guarantee a solution for any new melody or range.")
add('Develop an advanced study','For the melody-based cards, start with a contiguous C major cantus at seed 3. Match tonic and mode.',"""
Imitative counterpoint|Take 2-16 opening notes. Set delay in subject attacks. Enter 2-4 distinct diatonic offsets starting at 0. Try 0,7 for an octave or 0,4 for a tonal answer at the fifth.
Answer type|Strict preserves semitones. Diatonic preserves steps. Inversion flips contour. Tonal adjusts the fifth. Augmentation doubles durations and diminution halves them. Shorter delays overlap entries.
Prolonged counterpoint|Treat the source as structural soprano. Choose auto or a comma-separated figure cycle. The final tone stays plain. Keep structural reduction extracts the three-part framework for comparison.
Harmonize soprano|Choose major or minor. Give one-based phrase ends with at least three notes per phrase. The last end is added. Try end 4 and half,authentic. Choose plain, suspensions or flow. Soprano range is MIDI 57-81.
Historical voice leading|Choose one of 20 Chapter 10 analyses. Generate the standalone example and inspect which voices carry the technique. Compare a variation against that example before borrowing the idea.
""","For a chord-led four-part setting use SATB chorale. For a fixed upper melody use Harmonize soprano.")
chapter('Ruleset Studio')
add('Rules   /   Edit a built-in check','Select Cantus firmus and open Ruleset Studio > Configure rules. Work on a draft first.',"""
Find the rule|In Rules, search for step. Read its current level and the unit beside its threshold. The available controls depend on the generator.
Change emphasis|Choose preference and set weight to 2. A matching position earns two points. Weight affects the score. It cannot force a particular melodic move.
Change the boundary|Enable Custom threshold and enter 3 semitones. Steps through a minor third now qualify for this reward. Keep this draft for Compare.
""","Save a draft before switching cards or inspecting history. Generate with settings applies it.",('one',(3,104,394,529),[(320,234),(295,398),(259,482)]))
add('New condition   /   Set a ceiling','Use New condition to express a test at each position. This example favors notes up to E4.',"""
Name the condition|Enter ceiling. Use letters, digits, hyphens and underscores. Give each condition a distinct name. A policy can have up to 32 custom conditions.
Choose a measurement|Choose Pitch (MIDI). Use absolute pitch for register. Pitch class would treat every E as equivalent, regardless of octave.
Finish the test|Choose <= and 64. Leave the second test off, choose preference and set weight 1. Click Add condition. Use error only if every higher pitch must be rejected.
""","The capture focuses on the first test. Compound conditions and sustained notes are covered on p. 21.",('one',(395,104,786,382),[(690,234),(688,269),(667,344)]))
add('How the checks are scored','Read a rule as a test, a consequence and, where applicable, a weight.',"""
Levels|Error rejects a violation. Warning subtracts weight for a violation. Preference adds weight for a match. Info reports a violation without scoring it. Off skips the check.
Measurements|Pitch is a MIDI number. Pitch class folds octaves. Absolute distance ignores direction. Signed change tracks direction in one voice. Adjacent spacing compares neighboring voices.
Two tests|Enable the second condition. AND needs both tests. OR needs either. UNLESS requires the first to pass and the second to fail. For a closed register use pitch >= 60 AND pitch <= 72.
Counting|Tests include sustained values at each grid position. A missing comparison passes. If several voices violate the same condition at one position, it counts once there.
Search boundaries|Exposed thresholds can include step size, leap reversal, spacing and pitch recurrence. Reset recurrence for its length-dependent default. Available pitches, rhythm grids and fixed templates still constrain generation.
""","Edited paired policies use ordinary search. The exact joint fallback requires unmodified rules.")
add('Compare   /   Hear the difference','Keep seed, source and inspector settings fixed. Only the rule policy should differ.',"""
Set the baseline|A starts with the card rules. B follows the draft. Choose Capture draft as A if you want to compare two successive edits instead.
Generate both|Click Generate A and B previews. Each take must pass its own policy. Both are then scored under B, so A may fail the draft. Changed inputs invalidate the comparison.
Listen and decide|Play A and Play B. Read contributors and misses alongside totals. The screenshot compares step settings alone. Your ceiling may change both takes.
""","Identical takes are possible. A preview plays only the generator's output, including any voices it owns.",('two',(395,104,785,645),[(733,248),(731,308),(723,453)]))
add('Presets   /   Keep a personal policy','A preset stores overrides. The receiving card supplies its seed, key, range, source and profile.',"""
Save a revision|Name the draft Wider steps and choose Save new revision. The same name advances its history for this generator. A new name starts another series.
Recall it|Select a matching revision and Load into draft. Compare before generating. Existing cards retain their saved settings when the library changes.
Move it|Export selected revision to a new JSON path. Import as new revision validates a version 1 reaform.rules file up to 256 KiB. Refresh presets after external changes.
""","Find your library in ReaForm/Ruleset Studio under REAPER's resource directory.",('one',(786,104,1178,629),[(1081,234),(1108,392),(1101,519)]))
add('Blend   /   Borrow selected edits','Select a donor revision in Presets. In Blend, check the edits you want to transfer.',"""
Check compatibility|Different generators can share compatible measurements and rules. Read skipped IDs. With the same generator a donor default can clear an override.
Choose the amount|Enable Blend numeric settings. Halfway from weight 1 to 2 gives 1.5. Integer ties round upward. Discrete edits, including hard levels, switch at 50%.
Stage the mix|Use mix in draft, then Compare. At 0% the draft stays intact. At 100% the selected values come from the donor. Save a new revision if useful.
""","Restore card rules discards draft changes. Use built-in defaults clears the draft's overrides.",('two',(3,104,395,412),[(306,235),(263,286),(303,391)]))
chapter('Relationship Studio')
add('Open a network','Choose Generate > Harmony network or Structural duet. Press + Generate and select the card.',"""
Card|Use the inspector's Card menu to select an internal harmony, motif or structural line. Edit its properties here. The outer graph shows the entire network as one generator.
Link|Select a relationship by name. Read Behavior, From and To. The source can sound later than its dependent. Links can also favor a result that moves both endpoints.
Apply or discard|Scroll down to Solve and apply network. A successful solution commits the draft. On failure inspect the message and correct the draft. Discard network draft reverts it.
""","Current result describes committed music. Save the composition after applying changes.",side('harmony',191,570,740))
add('A   /   Make a dominant follow its target','Start a fresh Harmony network. Play the initial D7, G major, C major progression.',"""
Select the target|Choose xyz. Its Start beat is 4. Root is a pitch class, with C = 0, D = 2, E = 4 and G = 7. Change it to 9 and choose minor.
Fix the identity|Keep Lock root and Lock quality on. Leave Lock voicing off. An unlocked field offers a starting candidate. A lock requires the result to match.
Check the earlier chord|Inspect the function link from xyz to previous. Apply. Select previous and check for root 4, E7. The new middle chord is A minor. Following remains C major.
""","Dominant describes a dependency. The arrow runs from the target to the chord that precedes it.",side('harmony',294,414,614))
add('A   /   Let the voices move','Use the movement link to hear the difference between a fixed identity and a fixed voicing.',"""
Fix the destination|Choose following and enter 60 64 67 72 in voicing. Lock voicing and apply. Inspect xyz before and after. Both ends are free to move when neither voicing is locked.
Read movement|Select movement. The leading preference minimizes the sum of absolute semitone travel across four ordered voices. It does not test textbook part writing.
Adjust the influence|Change Weight or clear Enabled to compare the result. Use Keep realized voicing to copy a successful voicing into the draft and lock it. Apply to retain it.
""","Major, minor and dominant seventh use bounded four-note voicings. A valid chord can lie outside that set.",side('links',155,366,561))
add('A   /   Suggest a chord with a motif','Start again from the original harmony example. Unlock the root of xyz and keep its quality major.',"""
Enter the idea|Choose idea and replace its notes with 65 69 72. These belong to F major. The idea is silent here. It gives the generator evidence for the harmony.
Trace the influence|Select evidence. Check that implies goes from idea to xyz. Raise Weight to increase the cost of each outside pitch. Apply and inspect xyz for a preference toward F.
Extend the network|Duplicate a harmony card and set Start beat. Equal starts overlap. Each harmony lasts four beats. Duplicate a link, retarget From and To, then solve again.
""","Try locking previous to D against a locked A minor target. Release the earlier root to resolve the conflict.",side('evidence',263,465,624))
add('B   /   Hear the structural duet','Choose Generate > Structural duet. First hear the two lines that will carry the motifs.',"""
Choose the anchors|Select cantus. Anchor first places the opening note of each motif on the structural pitch. Try last, peak or trough on either structural line to change its outline.
Set the structure|Start with cantus seed 3 and partner seed 1. Choose the profile. Use Edit rules for individual generator policies. Change one seed at a time for comparison.
Switch layers|Change the pictured surface setting to structure, solve and play. Hear the cantus and first-species partner. Return to surface and apply. Use solo 1 and 2 to check each line.
""","The embellished surface preserves anchors, timing and spacing. Its extra notes are free of first-species rhythm.",side('duet',245,587,721))
add('B   /   Fit motifs to both lines','M1 and M2 alternate over the cantus. M3 and M4 do the same over the partner.',"""
Edit the cell|Choose M1. Enter one positive span per pitch. With spans 1 1 1 1 each attack occupies a quarter of the structural duration. Try 2 1 1 2 and listen for the longer edges.
Try a source|Generate twelve-tone source creates a row. Distribute attacks evenly uses the integer pulse grid and retains pitch order. For an existing graph line see p. 31.
Check the mapping|Inspect mapM1, from M1 to cantus. The motif is transposed to its anchor. Set Minimum gap in semitones. Zero allows unisons and prevents crossings.
""","The solver tries alternative motif pairs at each position and checks every overlap. A large gap may leave no pair.",side('motif',295,471,603))
add('Reuse a motif or vary a passage','Decide which edits should remain connected, then audition a limited change.',"""
Live or detached|Connect a ready monophonic output to the network and select a distinct motif per input. A live input overrides local notes. For a snapshot choose Source ID and Copy graph line into motif.
Limit the passage|Use 1-64 attacks per source. Spans follow attack distances and the final remaining duration. Rests and articulation are not separate fields. Set First 3 and Last 5 for positions three through five.
Choose a take|Find distinct takes tries eight rotations or voicing orders and returns up to four different event streams. Play a take. Use take in draft stages it. Solve and apply to commit.
""","Outside positions stay fixed. Use Release passage locks before changing a duet's underlying pitches.",side('takes',288,472,610))
add('Build form inside a network','Use Form and orchestration for the performance of this generator. A piece-wide flow is on p. 34.',"""
Order the ranges|Append sections. Start counts beats from zero. End 0 plays through the end. Repeats sets the count. Notes are clipped at boundaries. The screen plays 0-4, twice through 6-9, then 0-4.
Shape each part|Select Part. Set MIDI channel and initial and end velocities. The linear ramp is sampled at note starts. Assign instruments to the corresponding channels in REAPER.
Store a template|Open Relationship presets. Name and store a revision, apply and save. A matching generator in this document can recall its internal cards and links.
""","Seeds and performance plans are separate. Loading a template resets external mappings and passage locks.",side('form',246,537,664))
chapter('Arrangement & review')
add('Assemble a canvas','Open Palette & Canvas. This example has a populated palette. Your document may start empty.',"""
Collect ideas|Use + Palette Tab and + Material to sketch, capture or copy. Keeping an existing result in a palette references the same music. A copied realization is independent.
Place clips|Create a canvas with + Canvas Tab. Drag a card to + Clip or select it and click + Clip. Drop on an existing clip to insert before it. Drag clips to reorder or change rows.
Layer rows|Add a row for a second voice. Rows play together. Select a clip to vary just that placement. Use Canvas As Material files the combined result for reuse.
""","Canvas categories include Phrases, Harmony, Rhythm and Sections. Choose Sections for Arrange Piece.",('palette',(0,26,1130,524),[(194,194),(386,396),(158,464)]))
add('Arrange a return','Build two eight-beat section canvases. Open Arrange Piece to place them in a larger flow.',"""
Choose sections|Use the section cards above the flow. Place Section A first and Section B second. A section is reusable whenever its original material should return.
Bring A back|Add Section A again. The resulting A-B-A plays for 24 beats. Move a placement to change the order. Flow zoom changes only the display.
Vary the return|Select the final placement. Try a transposition or timing change. Compare the opening and final A. Editing the source instead changes all following placements.
""","A variation belongs to an occurrence. Keep the source unchanged when only the return should differ.",('arrange',(0,27,997,341),[(37,168),(345,282),(802,282)]))
add('Control a placement','Use the clip inspector for a repeatable variation. The order below is the processing order.',"""
Trim|Remove leading or ending rests where needed. Check the source duration first. A trailing rest may be the space that keeps a response aligned with another voice.
Pitch|Transpose in semitones or invert about an absolute MIDI pitch. A result outside MIDI range conflicts. Reduce the interval or change the axis and apply again.
Direction|Retrograde reverses the material. Raw MIDI needs paired note-on and note-off events by channel and pitch. Repair unmatched events at the source.
Timing|Set duration ratio, then repeat count. A four-beat source at ratio 1.5 repeated twice occupies twelve beats before added silence. Add space before or after the finished result.
Commit|Update MIDI automatically can update owned output fields. Turn it off for Apply Clip Changes or Revert Pending Changes. Turning it back on applies pending edits. Reset clears variation settings and pending changes.
""","Bypass transformations lets you hear the source while retaining settings. Instrument and range constraints survive Reset.")
add('Orchestrate a voice','Use Orchestrate to describe each row and check its practical limits before connecting an instrument.',"""
Select the row|Choose the intended canvas and voice. A row represents all of its clips in order. Check a clip first if only one occurrence has an awkward register.
Set the limits|Enter an instrument or voice description and lowest and highest MIDI pitches. Apply Voice Settings. Review conflicts and adjust the material or your chosen limits.
Route the sound|The name documents intent. Load the sound in REAPER. Link Row MIDI Output takes you to the selected voice's MIDI Links. Choose an existing destination and ownership there.
""","For a network's per-part channel and velocity ramp, use Form and orchestration on p. 32.",('orchestrate',(0,25,1450,338),[(555,161),(822,226),(90,265)]))
add('Trace and review the music','Open Composition Map to locate shared material before changing it. Then open Inspector for context.',"""
Read the map|Follow a source to its uses. Show individual clip transformations expands placement details. Select a result and use Open Selected On Canvas when available.
Record intent|Stage holds name, activity, scale, role and intent. Gather, Develop, Arrange and Orchestrate describe activities. Use Intent / Review for the overall dramatic plan.
Assess the result|Record keep, revisit or unreviewed and a note. A changed realization needs review again. Earlier observations remain available. Reviews can be saved offline.
""","Try a specific prompt. Does the returning motif remain recognizable when the second voice enters?",('map',(0,65,1140,520),[(118,302),(453,248),(779,286)]))
add('Compare versions and branch','Open History / Compare. A revision captures a document state. A branch keeps a line of work.',"""
Inspect a revision|Select an earlier state to inspect its material and changed fields. Historical inspection is read-only. Return to the current state to resume normal edits.
Create a branch|Name an alternative before experimenting. Keep separate approaches such as Quiet return and Full return. Make changes on the intended active branch.
Switch or restore|Switch to continue another branch. Restore an earlier state when you want its content back. A whole-composition restore can also replace linked source MIDI. Back up the project first.
""","Use an independent take for one musical result, a branch for the composition and a preset for reusable rules.",('history',(0,102,1060,298),[(273,132),(260,185),(279,246)]))
chapter('Working in REAPER')
add('Link a MIDI item safely','Start with a separate live document and disposable output item. Linking can immediately replace its notes.',"""
Prepare|Save the project and keep a backup. Remove existing links before switching hosts. Set Editing host to Linked REAPER. Choose a unique, independent MIDI item with the intended active take.
Decide direction|Select a source card for a read-only link from REAPER. Select a generated or derived result for an output link to REAPER. Select exactly one corresponding item in the project.
Choose ownership|Open MIDI Links. Contents and duration are the default owned fields. Position and track can also be owned. Check only fields ReaForm may replace on future updates.
Link|Click Link Selected MIDI Item. Inspect the item immediately, including start and end. Save the .RPP to retain project identity. Save the ReaForm document to retain the link.
Disconnect|Use Unlink to remove the binding. Verify the item before reusing it. Looped and pooled MIDI are unsuitable writable targets. Make an independent item first.
""","Keep the input and output distinct. Editing a linked generator can update its writable destination automatically.")
add('Capture changes from REAPER','Start with one edit to a linked source. Confirm its behavior before enabling continuous capture.',"""
Check the host|In Open / Setup verify Linked REAPER and the correct document. Edit a note in the source take in REAPER. Leave the destination untouched for this first check.
Capture once|Choose Capture Linked Edits Once. Inspect the source, a dependent and the destination. Check the wire policy if the dependent still plays an earlier result.
Monitor deliberately|Monitor linked MIDI groups nearby edits and ignores selection-only changes and the app's own writes. Turn it off before unrelated editing. It starts off when reopening.
""","If both ends changed, preserve the current project before resolving conflicts. See recovery on p. 43.",('setup',(0,27,1095,245),[(274,132),(192,163),(348,163)]))
add('Listen in project context','Use this listening pass to judge articulation, phrasing and balance with real instruments.',"""
Set up|Route channels to distinguishable instruments in REAPER. Verify item links and capture any outstanding edits. Stop the transport first. Choose the realization and its listening link.
Listen|Choose Listen in REAPER or Listen in Project Context. Playback starts at the linked item in its project. Other tracks can sound. ReaForm leaves instrument choice, solo and loop settings to you.
Check inner voices|First listen to each line on its own using REAPER's track or instrument controls. Restore the ensemble. Follow the inner line across a cadence. Note the beat where another attack masks it.
Balance|Change one variable at a time. Try channel level before revising note velocities. Compare the same passage at the same monitoring level. Check the return as well as the opening.
Finish|Choose Stop Listening. Restore any solos or mutes you changed. Save the review decision and notes against this realization. Only one ReaForm listening pass can run at a time.
""","A MIDI readback verifies events. Instrument balance and inner-voice clarity require an actual listening pass.")
add('Run a REAPER action on a copy','Use only actions you trust. An action can change more than the selected notes.',"""
Prepare scratch MIDI|Stop a separate scratch project with one track, one item, one MIDI take and no project or tempo markers. Select the item. In Workspace / Recovery choose Use Selected MIDI Item As Scratch Workspace. Reactivate the composition project.
Add the stage|Use Add / Gather to add an action with the desired input. In Stage set its numeric ID or named command and section. For a MIDI-editor action keep the editor open on the scratch take.
Control execution|Check event selection and capture scope. Parameters are a named JSON object for scripts that read them. Interactive waits for Run Stage. Automatic can run again when inputs change.
Choose completion|Use synchronous only for actions that finish before returning. Numeric actions default to this. Named commands default to external completion. Wait for the action to finish, then use Finish Action.
Cancel|Cancel Pending Action restores the previous scratch state. Finish or cancel before changing document, workspace, connections, host or branch. Avoid running the command a second time to finish it.
""","The scratch project must be different from every linked project. Test the full action on disposable material first.")
add('Recover interrupted work','Identify which state is at risk before trying another write. Preserve any later project edits first.',"""
Stale destination|If REAPER changed after capture, inspect both results. Save a separate backup. Capture legitimate edits, verify the target and explicitly retry the intended change.
Missing identity|Check project, track, item and active take. Resolve duplicate open copies of the same project. ReaForm will not substitute the active tab. Rebind only after confirming the intended destination.
Unfinished action|Reopen the original document path. If the action is pending use Finish Action or Cancel Pending Action. If only a scratch journal remains, Inspect Scratch Journal and use Cancel And Recover Scratch Action.
Blocked write|Open Workspace / Recovery. Review recovery records. Recover Captured MIDI State checks for later edits before replacing fields. Further updates remain blocked until the issue is resolved.
Force recovery|Force Recovery Of Captured State can overwrite subsequent work. Use it only after preserving later edits separately and confirming the earlier captured version is the one you want.
""","After recovery verify the actual notes and item boundaries, then save both files before enabling monitoring.")
chapter('Reference')
add('Other ReaForm windows','Load these scripts through the Action List when you need a separate experiment.',"""
Action window|reaper/gui_main.lua opens the earlier single-operation interface using the 0.9 binding. Select a ruleset, run generation, transformation or evaluation and inspect its output.
Pipeline|reaper/pipeline_main.lua opens the three-stage example. Begin with serialism and retrograde. Select a stage, choose the ruleset and transform, then supply named JSON parameters if needed.
Execution order|Run Pipeline executes Generate, Transform and Evaluate in order. Run Selected Stage requires a current upstream result. Evaluation addresses the transformed material.
Stale results|Editing settings invalidates that stage and later stages. Inspect earlier runs through history. Rerun to refresh before deciding which result to keep.
Save Pipeline|The initial path is pipeline_state_session.json beside main.lua. Load Pipeline replaces the in-memory registries. Restored results require a rerun. Keep these files separate from compositions and .RPP files.
""","For the card-to-card workflow return to reaper/composition_main.lua. An action stage is covered on p. 42.")
add('When a result surprises you','Start with the first symptom you can reproduce. Change one thing and check the result again.',"""
Window or tools missing|Check ReaImGui and the dependency folder (p. 4). Clear the library search. Verify the selected card and scroll the inspector. Leave historical inspection before editing.
Silent preview|Select a ready card. Check SWS and preview output. Wait for rendering. For a missing partner verify the layer inputs (p. 7). For missing project sound check track routing (p. 41).
A change stopped|Check draft versus committed result, bypass, manual update and pinned inputs. For a live motif check its external source. For a duet check frozen positions. For MIDI check ownership (p. 39).
Network conflict|Release one lock at a time. Check the endpoints, register, enabled links and gap. Exhausting the candidate set differs from stopping at the search budget. Listed rejections may overlap.
Only one take|Free a voicing, change the motif pool or widen the passage. Equal scores can describe different music. Lower harmony cost means less weighted movement or fewer implication misses.
Wrong duration|Check sequence versus layer, added rests, ratios and repeats. Network positions count from one. Form beats count from zero. Check the item duration ownership separately.
""","For a failed study use p. 17. For a blocked write or unfinished scratch action use p. 43.")
add('What to save and where','Use this checklist before closing a session or moving a composition to another machine.',"""
Musical result|Keep independent take for a result you want to edit separately (p. 14). Publish a definition for linked reuse in this document (p. 11). Both belong in the composition save.
Rule changes|Save new revision in Ruleset Studio for a personal policy. Export JSON to share it (p. 23). Generate with settings to commit the active draft to its own card.
Relationships|Store a Relationship preset to reuse internal cards and links. Apply the network, then save the document (p. 32). Preserve external sources and performance choices on the actual generator.
Whole composition|Check the active branch. Finish pending actions. Save the composition JSON including recipes, history, reviews and links. Keep a separate dated copy before moving or making major changes.
Project sound|Save the REAPER project with its MIDI, instruments and routing. Keep required media and plug-ins available. Reopen and verify both files with monitoring off before resuming edits.
""","For a reproducible handoff, include the ReaForm version, intended branch, linked project and a listening note.")
# Insert revised workflows among the existing study, studio and arrangement chapters.
old={i:p for i,p in enumerate(pages,3)}
pages=[]
def keep(*ids):
 for number in ids:
  family,*body=old[number]
  pages.append((sec,*body))
def panel(f,a,b,d):
 return f,(1138,110,1474,880),[(1446,a),(1446,b),(1446,d)]
def group(title,subtitle,body,tip,shots):
 add(title,subtitle,body,tip,('slices',shots,[]))
def right(f,y):
 return (f,(1140,y-67,1470,y+67),(1447,y))
chapter('Start here')
add('Choose a route','Use the linked page numbers to go straight to a task. For a first session, follow the first two routes.',"""
Set up|Install the dependencies and open an offline example (p. @install). Create a document you can reopen. Find the library, graph and inspector (p. @read).
Hear two voices|Build a cantus and a first-species partner (p. @first). For a study with different constraints, choose a generator (p. @choosegen) or edit a personal policy (p. @rules).
Shape a line|Enter three notes (p. @notes). Use a second melody to influence their contour (p. @follow), measure the result, then shape the velocities with a shared curve.
Keep the original|Take one MIDI file through a transposition and export two versions (p. @split). Follow the native stream instructions for a REAPER item (p. @native).
Build a piece|Package an idea as a group (p. @group), connect harmonies or distribute motifs (p. @network), then place sections and review performances (p. @canvas).
Look up a property|The reference starts on p. @streams. Each of the 48 outputs has one entry with its type, unit and meaning. See p. @trouble for unexpected results.
""","This edition follows ReaForm v2026.12.30.3. The local version number can differ on your installation.")
keep(4,5)
add('Read the workbench','The illustration shows an offline study in REAPER. Your selected theme controls colors and typography.',"""
Library|The left side holds published material, Source, Generate and a shared picker for the other four families. Scroll for shortcuts. Clear Search if a named tool disappears.
Graph|The central Follow Contour card has separate inputs for the phrase and its guide. The wires show which changes can reach it. Select any card to inspect the result.
Inspector|The right side shows the selected card, its inputs and settings. Scroll down for controls below the visible area. Open the Selection menu for MIDI Links, Connections and review.
""","Drag the background to pan, scroll to zoom or click Fit Graph. The overview jumps to a region.",('overview',(0,0,1480,947),[(191,502),(916,440),(1418,571)]))
add('Choose one of six card families','A family tells you what the card does. Its technique determines the settings and ports.',"""
Source|Bring in a REAPER item, a file or a custom sketch. A Source has no incoming wire. Choose the source mode first and click + Source (p. @source).
Generate|Choose a musical process and press + Generate. Some generators can start alone. Others ask for a reference line or optional motifs (p. @newgen).
Transform|Change existing notes or combine streams. Compose, Layer and Sequence are available here. Relate is represented by the two network techniques, also available in Generate (p. @network).
Analyze|Pass the material through and display measurements or a ruleset verdict. Look here for the earlier Evaluate workflow (p. @analyze).
Control|Share a numeric value across compatible targets. Shape velocity also accepts patterns, curves and seeded choices (p. @control).
Output|Choose a destination for delivery to an existing REAPER item or a new file. Output ends the branch. A linked output may write automatically (p. @output).
""","A group organizes existing cards. Publishing shares an output. Neither requires a seventh family.")
add('First project   /   A two-part study','Choose Cantus firmus and + Generate. Use seed 3. Keep the new card selected.',"""
Add the partner|Choose First species in Generate. Enable Use selected input, then press + Generate. Use seed 1 and match tonic and mode. The lower wire carries the reference.
Check what plays|Play the First species card. Expect just the partner. Click the cantus to hear its source. Ignore the neighboring Follow Contour branch in this larger example.
Hear the duet|Select one voice. Choose Transform > Layer Parts and + Transform. Click the other voice's output and then the layer input. Play the layer and save the composition.
""","Two connected voices should sound together. For separate timing or dynamics use p. @publish.",('partner',(398,520,1110,879),[(584,568),(773,693),(957,819)]))
keep(12)
chapter('Sources & wiring')
add('Select a source','Choose by where the next edit should happen. You can reuse the same source on several branches.',"""
Custom MIDI|Choose Custom MIDI and + Source for a sketch inside ReaForm. Select the source and use Edit MIDI. Follow the three-note exercise on p. @notes.
REAPER MIDI item|Use a live document and select one item with the correct take. Choose REAPER MIDI item and + Source. This creates an observed source. Future note edits take place in REAPER (p. @capture).
MIDI file|Choose MIDI file. Enter the full path including the filename and press + Source. The file becomes a snapshot in this composition. Reimport a changed file as another source to compare it.
Check the import|Supported files are Standard MIDI Files, format 0 or 1, up to 16 MiB with positive pulses per quarter note. The editable projection merges tracks by beat. The original bytes are retained (p. @split).
Reuse a result|For an independently editable take, copy a realization into a source. For linked reuse across workspaces, publish it (p. @publish). Choose Generate when the recipe should continue creating the line.
""","Keep the original file when opening older projects. A document cannot recreate bytes it never captured.",('filein',(1,321,222,491),[(183,376),(166,429),(189,457)]))
add('Sketch three notes','Select a Custom MIDI source. Enable Edit MIDI. Use this four-beat example for the following chapters.',"""
Enter the first attack|Use pitch 60, start 0, length 1, velocity 90 and channel 1. Click Add note. Start is an offset in quarter-note beats. Middle C is 60 here.
Finish the phrase|For note two use pitch 64, start 1 and length 1. For note three use pitch 67, start 2 and length 2. Click Add note after each change. Keep velocity and channel fixed.
Check the card|Expect three events over four beats. Call it Opening line. Use Edit source data for detailed edits. A linked source must be edited on its REAPER take.
""","The sketch grows when a note extends beyond the end. Update Sketch Length in Stage adjusts the tail.",('sketch',(1140,126,1472,681),[(1430,366),(1435,477),(1436,613)]))
keep(9)
add('Choose a stream or a property','Use the selected card to send a whole realization, one musical feature or the original MIDI payload.',"""
Material|The ordinary output carries the current realization. Use this when later transformations should hear your edits. The original stream has a separate button.
Property|Open Show properties and select Contour. The inspector gives its origin, axis and unit, then the values. Two positive steps describe our three ascending notes.
Connect|Click Connect Contour output and then the receiving Contour port. A Duration wire cannot drive that port. Inspect any named view with Analyze > Inspect property.
""","For byte preservation use Connect MIDI unchanged. Compare both routes on p. @split.",('props',(1140,126,1472,564),[(1441,207),(1444,441),(1446,523)]))
add('Read the musical data','A card can represent a single note, a chord, a passage or a whole piece. Its views share the same events.',"""
Intrinsic|ReaForm reads captured messages and note events. The pitch sequence 60, 64, 62 contains three attacks. Time is measured in quarter-note beats from zero. An offset take can include earlier events.
Derived|Those pitches give signed intervals +4 and -2, and contour +1 and -1. At beats 0, 1 and 3 their attack spacings are 1 and 2. Editing pitch can change contour while timing stays the same.
Assigned|A composer or generator may supply a key, meter, voice identity or phrase span. A named assignment takes precedence over a legacy field. Missing spelling is blank. Missing annotations may be empty or false.
Interpreted|An analysis may suggest F major for a passage assigned D minor. These readings coexist. The current assessment appears with Interpretations in the inspector. Its findings leave the original notes alone.
Recalculation|A new realization refreshes the views. A timing change can reorder attacks and thus alter intervals. Check manual and pinned wires before expecting a dependent to change.
""","The reference on p. @streams lists all outputs. Select a property in the inspector to see its definition in place.")
add('Read chords, voices and phrases','Choose the level of detail before interpreting a measurement.',"""
Onsets|The attack list sorts by time and retains event order for simultaneous notes. Each member of a chord consumes a pitch entry. Three notes starting together give three attacks and one onset.
Vertical texture|At an onset, include held notes and new attacks. A note released at that instant has ended. For pitches 60, 64, 67 the adjacent gaps are 4 and 3. All pairwise gaps are 4, 7 and 3.
Voices|A voice is an assigned part. Two voices can share a channel. Use Voice motion for intervals inside identified lines. Unidentified notes still count in Polyphony. A voice count of zero can occur in a sounding chord.
Structure|A span has an identity, start, duration and optional parent. A child must fit inside its parent. A four-beat phrase at beat 0 contains beats from 0 up to, but excluding, 4. Visual card groups are separate.
Meter|With an assigned fixed meter the first downbeat is bar 1, beat 1. Metric position is empty without a usable meter. This version does not follow meter changes or infer phrase boundaries.
""","A missing field means that information was not supplied. Inspect the sounding material before assigning a meaning.")
add('Match an output to an input','Start at the receiving card. Its current technique determines which connections it can use.',"""
Inspect property|Connect any named view to Analyze > Inspect property. The report shows the selected property. The outgoing material remains available to the next card.
Combine properties|Use Transform > Pitch + Rhythm. Send Pitch to Pitch and Rhythm to Rhythm. Choose the Dynamics variant for a third connection and send Velocity to Dynamics.
Follow a guide|Send the line to change to Material. Send the guide to the corresponding Pitch, Pitch class, Intervals, Contour or Velocity input. A full guide can supply the requested view, or you can wire that property explicitly.
Generate or assess|Supply the named musical roles required by the selected ruleset. To assess Second species, send its partner to Candidate and its original cantus to Cantus firmus. Run Evaluate with settings.
Control a setting|Choose the Control from the target parameter menu. Choose Local to disconnect it. A number supplied this way controls a setting independently of the incoming notes.
Deliver|Use the Output card's Material input for either the current Material or the explicit MIDI stream. Confirm which one appears in Source before writing (p. @output).
""","If a connection is rejected, check the selected technique, the exact property name and the direction of the wire.")
keep(11)
chapter('Transform, analyze & control')
keep(10)
group('Guide one line with another','Select Opening line (p. @notes). Choose Transform > Follow Contour and press + Transform.',"""
Supply the material|Opening line is the subject. Make a cantus at seed 3. Select it, open Show properties and choose Contour. Connect that property to the second port.
Choose the influence|Select Follow Contour. Check both sources. Choose Influence and Stretch. Enter 75 for strength. The guide will shape the direction of motion.
Apply and listen|Press Apply relationship. The first subject pitch anchors the result. Compare it with the source. A guide that already agrees with the phrase may leave it unchanged.
""","Use Apply relationship for the wire. Apply settings controls the card's own parameters.",[right('follow',304),right('follow',585),right('follow',685)])
add('Choose how a guide fits','A Follow transformation answers two questions. Which guide position applies, and how strongly?',"""
Musical feature|Pitch supplies absolute notes. Pitch class takes the closest match and breaks a tritone tie downward. Velocity guides attack strength. Intervals copies signed steps. Contour keeps direction and uses the subject step size, with a minimum moving step of one.
Supply or Require|Supply uses the proposed value. Require checks whether the current value already agrees and reports the first mismatch. Interval and contour operations preserve the first pitch.
Influence|Enter 0 to retain the subject or 100 to reach the proposed value. A 50% pitch influence from 60 toward 72 gives 66. Intermediate values round to the nearest integer, with ties upward.
Cycle or Exact|Cycle repeats guide entries in order. Exact requires equal counts. Pitch and Velocity align attacks. Intervals and Contour align transitions, so four notes provide three positions.
Stretch or Time|Stretch distributes guide indices over subject positions. Time matches relative elapsed time. Timed matching chooses the latest guide onset at or before the mapped point and clamps at the ends.
Beat or Phrase|Beat uses the same beat offset. Phrase maps relative time within corresponding authored phrase spans. It requires a unique containing subject phrase and a matching guide phrase.
""","Choose a network when both ends must influence the same solution (p. @network). Follow works downstream.")
add('Analyze without changing the notes','Select Follow Contour or Opening line. Choose Analyze, choose the technique and click + Analyze.',"""
Choose a question|Pitch and intervals reports range and distinct pitches. Rhythm and texture reports attacks, density, silent spans and peak simultaneous notes. Inspect property reads a named wire.
Set the test|For Pitch and intervals use a limit of 2 semitones. Click Apply settings. With 60, 64, 67 neither of the two intervals is within the limit. Check the count against the pitches.
Read a verdict|For ruleset analysis select the candidate and choose its ruleset under Analyze. Add any reference line requested. Evaluate with settings updates the score and findings. Ready means the check ran.
""","A matching generator supplies its saved policy when you create the analyzer. Later policy edits remain separate.",('stats',(1140,145,1473,697),[(1446,289),(1446,543),(1446,607)]))
group('Shape a phrase with a shared curve','Select the analyzed line. Add Transform > Shape velocity. Its local percentage starts at 80.',"""
Create a control|Choose Control > Numeric control and click + Control. Rename it Phrase dynamics. Set Mode to Curve and enter 55 110 80 in Values.
Apply the control|Click Apply settings. Reselect Shape velocity. Open the percent menu and choose Phrase dynamics. Local returns to the stored percentage.
Verify the result|Control points are evenly spaced in time. At beats 0, 1 and 2 in a four-beat phrase the original velocity 90 becomes 50, 74 and 99. A held note keeps its attack velocity.
""","The local value 80 stays visible while the control is connected. The percent selector shows which value governs playback.",[right('knob',368),right('knob',517),right('gain',434)])
add('Choose a control mode','A Control supplies numeric values. Assign it in the receiving inspector. You can share it across targets.',"""
Constant|The first value drives a seed, transposition, time ratio, repeat count, MIDI channel, interval limit or velocity percentage. Choose a compatible target. Integer fields require whole numbers.
Pattern|Shape velocity reads one percentage per note and wraps to the beginning. With 100 60, the first and third attacks retain their velocity. The second and fourth use 60%.
Curve|Shape velocity samples a straight line between neighboring points at each note start. The final point lies at the end of the material, so the last attack may occur before the curve reaches that value.
Random|Shape velocity makes a seeded choice from the list per attack. Keep the seed for a repeatable comparison. Changing note order can change which pitch receives a particular choice.
Shared edits|Enter up to 256 numeric values separated by spaces or commas. Click Apply settings. Check every receiving card after a change. To disconnect one, select Local in its parameter menu.
""","Pattern, Curve and Random currently drive velocity percentage. Use Constant for the other supported targets.")

chapter('Generate & study')
keep(13)
group('Create or switch a generator','Try the first two steps in a fresh workspace. Preview the third step without committing it.',"""
Start a line|Choose Cantus firmus and + Generate. Check the Ruleset and seed in the inspector. The default seed is 3. Keep the tonic and mode for the partner.
Request a partner|Choose First species. Turn off Use selected input and add the generator. Choose Connect Cantus firmus and pick the line. For an immediate connection, select the line first and enable Use selected input.
Preview a change|Reselect the cantus. Choose Twelve-tone row under Ruleset. Read the proposed inputs and output type. Choose Cancel change to keep the exercise.
""","Try Second species in place of First species. Both need a single line that satisfies the selected musical policy.",[right('gen',346),right('partner',485),right('switch',562)])
add('Keep settings when switching','A card can remember several generator setups. Only one recipe is active at a time.',"""
Before switching|Protect a good take in History. Save any uncommitted Ruleset Studio edits as a personal revision. Inspect writable outputs before applying a change.
Review inputs|Read the proposed input names and update modes. Keep a compatible source, restore a previous one or select a replacement. A valid port does not guarantee a musical solution.
Apply|Click Apply ruleset change. A failed realization retains the previous revision. Success can update automatic dependents and linked MIDI items. Check the result on each branch.
What stays|The card keeps its identity, custom name, constraints and outgoing wires. Each visited generator keeps its committed settings. Switching to a generator without inputs stores the previous input group.
Return|Switch back to restore the inputs. A saved network motif group returns in order. A source that moved out of the workspace or was deleted may need replacing. Use History for a whole-document recovery.
""","Named shortcuts use the same generator defaults. A shortcut can take the selected line immediately.")
keep(14,15,16,17,18)
chapter('Ruleset Studio')
keep(*range(19,25))
chapter('Relationship Studio')
keep(*range(25,33))
chapter('Groups & arrangement')
group('Group a working chain','Try grouping Follow Contour and Shape velocity in a direct chain. Leave the guide and Control outside.',"""
Choose members|Open Manage groups. Check the member cards, name the group Shape phrase and press Group checked cards. For nested groups, include a complete subgroup.
Read the boundary|Find the collapsed group. Incoming wires still feed their original targets. Use the manager to retarget an unpinned input. Use Out for the member whose result you want to send.
Edit inside|Double-click the collapsed group or open its tab. Change a member setting. Return with All cards. Ungroup removes the container and leaves the processing chain in place.
""","Grouping changes the view. To hear simultaneous parts use Layer Parts. To join them in time use Arrange in Sequence.",[('group',(0,575,223,710),(184,650)), ('group',(817,275,1114,462),(1076,348)),('group',(235,72,550,169),(350,109))])
add('Reuse a group','Choose how much the new instance should share with the original.',"""
Live reference|For a shared musical result, publish the output (p. @publish). Every linked reference can follow a later edit. For a shared parameter, attach a Control outside the group before collapsing it.
Local template|Choose Save as template for a snapshot in this document. Insert creates a fresh set of cards and internal connections. External inputs still point to the same sources. Edit the copies independently.
Portable template|Include all input sources and controls. Remove historical pins. Choose an unused JSON path and export the desired revision with its numbered button. The file limit is 16 MiB.
Leave behind|Project-specific definitions, references, canvas objects, REAPER actions and native bindings stay in the original document. A portable template carries active recipes and source data only.
Insert elsewhere|In the destination composition, import the template and click Insert. Verify the external connections and play each output. Recreate any required project links deliberately.
""","Keep the composition for branch history and the settings of inactive generators.")
keep(*range(33,39))
chapter('Output & MIDI')
add('Choose a destination','Select the last musical card, then choose Output > MIDI destination and click + Output.',"""
Check the input|Select the Output card. Confirm the source name, duration and event count. Here Material from Shape velocity delivers the performed line. An Output ends its branch.
Send to a project|In a linked document, select one independent MIDI item. Use Choose REAPER MIDI item. Review ownership before linking (p. 39). Linking can immediately replace owned fields.
Write a file|Enter a new path with the extension for your stream and press Export MIDI file. Use a separate name for every comparison. The source file stays untouched.
""","An Output creates no tracks or instruments. Play previews the card. Listen in REAPER uses the linked project.",('sink',(1140,138,1470,630),[(1446,290),(1446,458),(1446,566)]))
group('Split edited and original MIDI','Use a copy of a format 0 or 1 MIDI file. For this test, use a line with MIDI pitches 60, 64 and 67.',"""
Import once|Choose Source > MIDI file and load the file. Inspect MIDI under Show properties. Add Transform > Transpose and set +7. Play the transformation to check the higher line.
First destination|With Transpose selected add a MIDI destination. Name it Edited. Confirm Material in the source line. Export to a fresh Edited.mid. Expect pitches 67, 71 and 74.
Second destination|Reselect Transpose and add another destination. Name it Original MIDI. Reselect Transpose, press Connect MIDI unchanged, then click the second Output's Material input. Check for MIDI in its source line.
""","The two cards share a transformation. Only the Material branch follows its pitch change when original bytes are present.",[right('filein',450),right('edited',290),right('raw',290)])
group('Verify the two exports','Select Original MIDI. Read the stream indicator before writing. A note preview cannot establish byte identity.',"""
Confirm the route|Check the Exact MIDI message. A file source needs a new .mid or .midi path. A native REAPER buffer uses .reapermidi. Keep the original encoding for exact preservation.
Export the original|Enter Original.mid in a new location and click Export MIDI file. Compare the result with the input using a binary comparison. The entire file should match, including its track structure and metadata.
Verify the edit|Return to Edited. Check for Material output. Reopen Edited.mid as a separate Source and inspect Pitch. Its events should reflect the seven-semitone change. Check the original separately for 60, 64 and 67.
""","To preserve several inputs, route each source to its own Output before layering or sequencing them.",[right('raw',492),right('raw',571),right('edited',491)])
add('Preserve a native REAPER stream','Use this route when event order, offsets, flags, release messages or empty events matter.',"""
Capture|In linked mode, select the source item and capture it as a REAPER MIDI item Source. Keep this observed item separate from the destination. Save the composition to retain timing information.
Route|Add a MIDI destination. Reselect the captured source and choose Connect MIDI unchanged. Click the Material port on the Output. Confirm the Exact MIDI notice.
Archive|For a standalone event buffer, export to a fresh .reapermidi path. Keep the composition with it for resolution, origin and source length. A standard MIDI player expects a different format.
Write to a take|Use an independent disposable destination with the same pulses per quarter note (PPQ) and origin. Select Choose REAPER MIDI item and grant contents ownership only after checking the target.
Check|ReaForm compares the packed bytes after writing. Even a changed selection flag or terminal event can fail verification. On mismatch, inspect recovery (p. 43) before attempting another write.
""","For a normal musical edit, connect Material and follow the item-linking checklist on p. 39.")
add('Know what survives export','Choose the route by the result you need. Equality of pitches alone cannot prove an exact copy.',"""
File to same format|Unchanged MIDI preserves the captured file, including track chunks, text, tempo, SysEx, running status, release velocities and event encoding. Material exports a new format 0 file at 960 PPQ.
Native to native|An unchanged REAPER buffer preserves offsets, order, auxiliary messages and flags. Exact project writes also require matching timing geometry. A raw archive stores the buffer separately.
Across formats|Use Material to convert between file and native formats. Exact mode rejects a format change. Keep an original in its own format. Inspect channel events, timing and metadata in the converted result.
No captured bytes|Custom and generated notes render the current events at 960 PPQ with zero origin. An older document missing the original payload cannot recover discarded bytes. Reimport the original if available.
Several sources|A merged realization may have no single original. For an exact copy, go back to the relevant Source. On a single-input edit that retains a payload, MIDI still exposes the captured source.
""","A property inspection reads the current material. It does not modify the captured bytes.")
keep(39,40,41)
chapter('Host tools & recovery')
keep(42,43,44)
add('Diagnose missing musical data','Begin with the selected card and revision. Compare Show properties there with the receiving card.',"""
No note readings|A zero-velocity note-on is a release. A release pairs with the oldest outstanding attack on the same channel and pitch. Broken pairs can block note analysis. Preserve the original MIDI before repairing notes.
Different counts|Count one attack per note and at most one fewer transition than attacks. A vertical view has one entry per distinct start time. With just one note, a blank Contour is expected.
Empty or false|An empty range has no endpoints. Spelling can be blank. Missing annotations can use false to keep entries aligned. Articulation can be false when simultaneous attacks leave zero spacing.
Missing structure|Check parent identities, unique names for span IDs and containment. Cycles and missing parents are invalid. Meter, voice and phrase boundaries need explicit data. An interpretation does not assign a key.
Large textures|A realization supports up to 100,000 events. Vertical interval expansion stops at one million distances per read. Inspect a smaller passage when later pairs are unavailable.
Stale reading|Recheck the source revision. Refresh a manual dependent or deliberately change its pin. For a changed policy, reopen the analyzer settings and confirm which policy it holds.
""","An exact copy requires a captured payload. To diagnose a file that sounds right but differs in bytes, see p. @split.")
keep(45,46)

chapter('Output reference')
catalog={}
for line in Path('docs/material-properties.md').read_text(encoding='utf-8-sig').splitlines():
 if line.startswith('## '):
  key=line[3:];catalog[key]=[]
 elif line.startswith('| ') and not line.startswith(('| Output |','| ---')):
  catalog[key].append([s.strip() for s in line.strip('|').split('|')])
assert len({r[0] for a in catalog.values() for r in a})==sum(map(len,catalog.values()))==48
for key,title,sub,tip in [
('Streams','Streams and analysis','The first two outputs carry whole streams. Interpretations is the sole member of the Analysis family.','Intrinsic facts come from the material. An interpreted reading can disagree with an assigned value.'),
('Pitch','Pitch','An attack is a note start. A transition connects two successive attacks, including ties in start time.','For 60, 64, 67, the intervals are +4 and +3. Contour records just the two upward directions.'),
('Time','Time','All elapsed times use quarter-note beats. An attack belongs to a note. An onset may contain several attacks.','Check Duration for the whole span and Durations for individual sounding lengths.'),
('Expression','Expression','Use Velocity for a note-by-note guide. Inspect the message views for performance gestures between notes.','A controller or wheel message only produces an audible change if the destination instrument responds.'),
('Texture','Texture','Read sounding combinations at onsets. Use explicit voice identities for horizontal comparisons.','A MIDI channel can contain several lines. Use voice annotations when line identity matters.'),
('Structure','Structure','Read labels and boundaries already attached to the material. A blank view can mean missing annotations.','For Phrase alignment supply unambiguous phrase spans in both the subject and the guide.'),
('Context','Context','Assigned fields take precedence over older fields. Check Interpretations separately for analytical readings.','A pitch collection alone supplies no declared key. Check the originating material for missing context.')]:
 rows=catalog[key]+(catalog['Analysis'] if key=='Streams' else [])
 pages.append((sec,title,sub,rows,tip,None))
idx={p[1]:i for i,p in enumerate(pages,4)}
mapping={n:idx[v[1]] for n,v in old.items() if v[1] in idx}
mapping.update({7:9,8:11})
for name,prefix in dict(install='Install',read='Read the workbench',first='First project',choosegen='Choose a generator',rules='Rules   /',notes='Sketch three',follow='Guide one',split='Split edited',native='Preserve a native',group='Group a',network='Open a network',canvas='Assemble',streams='Streams and',trouble='When a result',source='Select a source',newgen='Create or',analyze='Analyze without',control='Shape a phrase',output='Choose a destination',publish='Publish and',capture='Capture changes').items():
 mapping['@'+name]=next(i for t,i in idx.items() if t.startswith(prefix))
def fix(txt):
 def ref(m):
  n=m[2]
  return m[1]+str(mapping[int(n) if n.isdigit() else n])+('-'+str(mapping[int(m[3])]) if m[3] else '')
 return re.sub(r'(pp?\. )(@\w+|\d+)(?:-(\d+))?',ref,txt)
for j,(s,t,sub,rows,tip,img) in enumerate(pages):
 if t=='Select a source':img=None
 if t.startswith('First project'):
  img=('slices',[('partner',(386,535,722,698),(615,628)), ('partner',(700,662,985,858),(904,722)),('layer',(528,284,829,511),(790,394))],[])
 if img and len(rows)!=3:raise ValueError(t)
 pages[j]=s,t,fix(sub),[[fix(txt) for txt in row] for row in rows],fix(tip),img

c=Canvas('output/manual/revision.pdf',pagesize=(852,600))
c.setTitle('ReaForm | Complete user guide | Six-card edition')
c.setAuthor('ReaForm')
def rect(x,y,w,h,col,r=0):
 c.setFillColor(HexColor(col)); c.roundRect(x,600-y-h,w,h,r,stroke=0,fill=1)
def tx(x,y,s,z=14,f=R,col=ink):
 c.setFillColor(HexColor(col));c.setFont(f,z); c.drawString(x,600-y,s)
def wrap(s,w,z,f):
 a=['']
 for t in s.split():
  q=(a[-1]+' '+t).strip()
  if fm.stringWidth(q,f,z)>w:a.append(t)
  else:a[-1]=q
 return a
def para(x,y,s,w,ht,z=15,f=R,col=ink):
 while True:
  a=wrap(s,w,z,f)
  if len(a)*1.18*z<=ht:break
  z-=.25
 if z<12:print(i,s[:20],z)
 for j,t in enumerate(a):
  if fm.stringWidth(t,f,z)>w:print('long',i,t)
  tx(x,y+j*z*1.18,t,z,f,col)
  for m in re.finditer(r'pp?\. (\d+)',t):
   jump(x+fm.stringWidth(t[:m.start()],f,z),y+j*z*1.18-z, fm.stringWidth(m.group(),f,z)+3,z+2,int(m[1]))
def jump(x,y,w,h,n):
 c.linkRect('',str(n),(x,600-y-h,x+w,600-y),relative=0,thickness=0)
def num(x,y,n,badge=False):
 c.setStrokeColor(HexColor(ink));c.setFillColor(HexColor(amber if badge else light))
 c.circle(x,600-y,10,stroke=int(badge),fill=1)
 tx(x-3.4,y+4.2,str(n),13,B,ink if badge else teal)
def shot(f,box,area,points,start=1):
 path='output/'+('theme-shots/duet' if f=='basic' else ('guide2026/' if f in ['setup','graph','transform','one','two','history','arrange'] else 'manual/')+f)+'.jpg'
 W,H=Image.open(path).size
 l,t,r,b=box;x,y,w,h=area
 k=min(w/(r-l),h/(b-t));x+=(w-(r-l)*k)/2;y+=(h-(b-t)*k)/2
 c.saveState();p=c.beginPath();p.rect(x,600-y-(b-t)*k,(r-l)*k,(b-t)*k);c.clipPath(p,stroke=0)
 c.drawImage(path,x-l*k,600-y-(H-t)*k,W*k,H*k);c.restoreState()
 for j,(u,v) in enumerate(points,start):num(x+(u-l)*k,y+(v-t)*k,j,True)
def mark(i,title):
 c.bookmarkPage(str(i));c.addOutlineEntry(title,str(i),0)
def foot(i):
 rect(36,558,780,1,light);tx(36,580,'ReaForm    /    Complete user guide',11,B,mut)
 tx(649,580,'Back to contents',12,B,teal);jump(636,561,115,36,2 if i<47 else 3)
 tx(794,580,'%02d'%i,13,B)
mark(1,'ReaForm')
rect(0,0,852,600,ink)
tx(48,55,'COMPOSITION WORKBENCH     /     REAPER',14,B,amber)
tx(45,166,'ReaForm',83,G,white)
tx(49,213,'Complete user guide',32,R,white)
tx(50,257,'Six card families, musical properties and MIDI pass-through',19,R,'#B4DFD5')
for j in range(17):rect(50+j*47,302,.6,153,'#35525B')
for j in range(4):
 for a,b in enumerate([2,0,1,3] if j%2==0 else [2,3,2,0]):
  x=51+188*j+47*a
  rect(x,339+10*b-10*[0,2,1,3][j],42,8,'#6CCBB8',3)
  rect(x,398-9*b+10*[0,2,1,3][j],42,8,amber,3)
tx(50,531,'SIX-CARD EDITION    /    v2026.12.30.3    /    30 DEC 2026',13,B,white)
rect(614,499,191,48,light,8);tx(634,529,'Open contents     >',17,B,teal);jump(614,499,191,48,2);c.showPage()
print(len(pages)+3)
for part in range(2):
 dest=3-part
 mark(2+part,'Contents '+str(part+1))
 tx(36,54,'Contents    /    '+str(part+1),30,G)
 tx(438,51,'Select a topic to jump to it.',14,R,mut)
 rect(643,25,173,40,light,6);tx(662,51,['More topics     >','<     Earlier topics'][part],16,B,teal);jump(643,25,173,40,dest)
 for col in range(2):
  x=36+col*400;y=74;last=''
  a,b=[(0,21),(21,43),(43,59),(59,len(pages))][part*2+col]
  step=466/(b-a+sum(1 for k in range(a,b) if k==a or pages[k][0]!=pages[k-1][0]))
  for j,(s,t,*_) in enumerate(pages[a:b],4+a):
   if s!=last:
    y+=step;tx(x,y,s.upper(),11,B,teal);last=s
   y+=step;tx(x,y,'%02d'%j,12,B,teal);tx(x+33,y,t,13.5,B);jump(x,y-13,375,step,j)
 tx(36,580,'ReaForm    /    Complete user guide',11,B,mut);tx(794,580,'0'+str(part+2),13,B);c.showPage()
for i,(s,t,sub,rows,tip,img) in enumerate(pages,4):
 mark(i,t)
 tx(36,32,'REAFORM     /     '+s.upper(),12,B,teal)
 rect(656,24,160,4,light);rect(656,24,160*i/(len(pages)+3),4,teal)
 tx(35,74,t,30,G)
 para(36,103,sub,780,21,15.5,R,mut)
 if s=='Output reference':
  for x,l in [(36,'OUTPUT  /  ORIGIN'),(214,'TYPE  /  UNIT'),(418,'MEANING')]:tx(x,137,l,11,B,teal)
  h=350/len(rows)
  for n,(name,origin,axis,unit,desc,deps) in enumerate(rows):
   y=146+h*n
   rect(36,y,780,1,light)
   tx(36,y+16,name,14,B);tx(36,y+31,origin,12,R,teal)
   tx(214,y+16,axis,12.5,B);tx(214,y+31,unit,12,R,mut)
   para(418,y+16,desc,396,h-5,14)
   if deps and h>53:para(418,y+h-6,'Uses '+deps,396,16,12,R,teal)
  rect(36,503,780,42,light,6);para(49,529,tip,755,21,14,B,teal)
 elif img:
  f,box,pts=img
  wide=f!="slices" and (box[2]-box[0])/(box[3]-box[1])>2
  sw=435 if f in ('graph','overview') else 325
  crops={
  25:[('harmony',191),('harmony',571),('links',796)],
  26:[('harmony',294),('harmony',414),('harmony',614)],
  27:[('links',150),('links',399),('links',559)],
  28:[('evidence',268),('evidence',461),('evidence',658)],
  29:[('duet',245),('duet',575),('duet',720)],
  30:[('motif',279),('motif',387),('motif',548)],
  31:[('motif',451),('takes',468),('takes',608)],
  32:[('form',255),('form',605),('takes',142)]}
  crops={mapping[k]:v for k,v in crops.items()}
  if f=='slices':
   for ix,(name,area,pt) in enumerate(box):
    shot(name,area,(36,124+ix*142,325,130),[pt],ix+1)
  elif i in crops:
   for ix,(name,cy) in enumerate(crops[i]):
    shot(name,(1130,cy-68,1470,cy+68),(36,124+ix*142,325,130),[(1446,cy)],ix+1)
  elif i==mapping[37]:
   for ix,(name,area,pt) in enumerate([('map',(0,200,380,368),(132,306)),('inspector',(825,366,1205,534),(1123,473)),('inspector',(0,230,380,398),(134,355))]):
    shot(name,area,(36+ix*265,142,249,160),[pt],ix+1)
  else:shot(f,box,(36,122,780,227) if wide else (36,124,sw,414),pts)
  for idx,(label,body) in enumerate(rows):
   x,y,w=(36+idx*265,378,245) if wide else (sw+64,150+idx*114,750-sw)
   num(x+10,y-5,idx+1);tx(x+27,y,label,16,B)
   para(x,y+22,body,w,96 if wide else 87,14 if wide else 15,R,mut)
  if wide:rect(36,503,780,42,light,6);para(49,529,tip,755,21,14,B,teal)
  else:
   rect(sw+63,472,753-sw,68,light,6);para(sw+76,494,tip,726-sw,51,14,B,teal)
 else:
  h=374/len(rows)
  for idx,(label,body) in enumerate(rows):
   y=125+idx*h
   rect(36,y,780,1,light);para(36,y+23,label,165,h-12,16,B,teal);para(221,y+23,body,593,h-10,15.5,R,ink)
  rect(36,503,780,42,light,6);para(49,529,tip,755,21,14,B,teal)
 foot(i);c.showPage()
c.save()

