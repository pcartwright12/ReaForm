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
add('Connect and organize cards','A wire carries musical material. Screen position only helps you read the drawing.',"""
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
Publish|Select a result, choose Define Material, name it and click Publish to library. A green terminal card is its definition. Publishing is local to this document.
Reference|Open Phrases, Sections or a new tab made with +. Click the name in Published Material. Open definition follows the reference back. Show reference travels forward.
Compose|Select Motif A, choose Compose and connect Motif B to Rhythm. Rhythm supplies timing, rests, lengths and default velocity. Pitch and optional Dynamics cycle by onset. Each chord note consumes an entry, in event order for ties.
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
""","For a simple pitch experiment, publish a twelve-tone row as the Pitch source for Compose (p. 11).")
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
add('Open a network','Choose Generate > Harmony network or Structural duet. Select the new generator in the graph.',"""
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
c=Canvas('docs/ReaForm-Complete-Guide.pdf',pagesize=(852,600))
c.setTitle('ReaForm | Complete user guide | Relational edition')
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
 tx(649,580,'Back to contents',12,B,teal);jump(636,561,115,36,2)
 tx(794,580,'%02d'%i,13,B)
mark(1,'ReaForm')
rect(0,0,852,600,ink)
tx(48,55,'COMPOSITION WORKBENCH     /     REAPER',14,B,amber)
tx(45,166,'ReaForm',83,G,white)
tx(49,213,'Complete user guide',32,R,white)
tx(50,257,'From a first musical card to a linked composition',19,R,'#B4DFD5')
for j in range(17):rect(50+j*47,302,.6,153,'#35525B')
for j in range(4):
 for a,b in enumerate([2,0,1,3] if j%2==0 else [2,3,2,0]):
  x=51+188*j+47*a
  rect(x,339+10*b-10*[0,2,1,3][j],42,8,'#6CCBB8',3)
  rect(x,398-9*b+10*[0,2,1,3][j],42,8,amber,3)
tx(50,531,'RELATIONAL EDITION     /     30 DEC 2026',13,B,white)
rect(614,499,191,48,light,8);tx(634,529,'Open contents     >',17,B,teal);jump(614,499,191,48,2);c.showPage()
print(len(pages))
mark(2,'Contents')
tx(36,56,'Contents',33,G)
tx(460,52,'Select a topic to open its page.',15,R,mut)
for col in range(2):
 x=36+col*400;y=78;last=''
 for j,(s,t,*_) in enumerate(pages[col*22:col*22+22],3+22*col):
  if s!=last:
   y+=18;tx(x,y,s.upper(),11,B,teal);last=s
  y+=18;tx(x,y,'%02d'%j,12,B,teal);tx(x+33,y,t,13.5,B);jump(x,y-13,375,17,j)
 print(y)
foot(2);c.showPage()
for i,(s,t,sub,rows,tip,img) in enumerate(pages,3):
 mark(i,t)
 tx(36,32,'REAFORM     /     '+s.upper(),12,B,teal)
 rect(656,24,160,4,light);rect(656,24,160*i/46,4,teal)
 tx(35,74,t,30,G)
 para(36,103,sub,780,21,15.5,R,mut)
 if img:
  f,box,pts=img
  wide=(box[2]-box[0])/(box[3]-box[1])>2
  sw=435 if f=='graph' else 325
  crops={
  25:[('harmony',191),('harmony',571),('links',796)],
  26:[('harmony',294),('harmony',414),('harmony',614)],
  27:[('links',150),('links',399),('links',559)],
  28:[('evidence',268),('evidence',461),('evidence',658)],
  29:[('duet',245),('duet',575),('duet',720)],
  30:[('motif',279),('motif',387),('motif',548)],
  31:[('motif',451),('takes',468),('takes',608)],
  32:[('form',255),('form',605),('takes',142)]}
  if i in crops:
   for ix,(name,cy) in enumerate(crops[i]):
    shot(name,(1130,cy-68,1470,cy+68),(36,124+ix*142,325,130),[(1446,cy)],ix+1)
  elif i==37:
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

