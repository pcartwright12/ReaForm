"""Engrave the six reviews from written pitches. Verify note boundaries via MIDI."""
from pathlib import Path
from collections import defaultdict
import re, subprocess, json, sys
from xml.etree.ElementTree import Element, SubElement, ElementTree, parse
import mido

folder=Path('output/whole-review')
scores=defaultdict(lambda:defaultdict(list))
for row in (folder/'written.tsv').read_text().splitlines():
    name,v,t,d,p,label,h=row.split()
    step,alter,octave=re.fullmatch(r'([A-G])([#b]*)(-?\d+)',label).groups()
    o=int(octave)
    assert (o+1)*12+[0,2,4,5,7,9,11]['CDEFGAB'.index(step)]+alter.count('#')-alter.count('b')==int(p)
    written=(step,alter.count('#')-alter.count('b'),o)
    scores[name][int(v)].append((round(float(t)*8),round(float(d)*8),int(p),written))

def tag(e,name,text):
    SubElement(e,name).text=str(text)
jobs=[]
for name,voices in scores.items():
    bar=8 if name in ('Breaks','Nested') else 32
    doc=Element('score-partwise',version='4.0')
    tag(doc,'movement-title',name)
    parts=SubElement(doc,'part-list')
    for v in sorted(voices,reverse=True):
        pid='P'+str(v+1)
        tag(SubElement(parts,'score-part',id=pid),'part-name','Voice '+str(v+1))
        part=SubElement(doc,'part',id=pid)
        time=0
        for t,d,p,token in voices[v]:
            assert t>=time
            while time<t+d:
                if time%bar==0:
                    measure=SubElement(part,'measure',number=str(time//bar+1))
                    if not time:
                        attr=SubElement(measure,'attributes')
                        tag(attr,'divisions',bar//4)
                        tag(SubElement(attr,'key'),'fifths',2 if name=='Breaks' else 0)
                        meter=SubElement(attr,'time')
                        tag(meter,'beats',4)
                        tag(meter,'beat-type',4)
                        bass=sum(e[2] for e in voices[v])/len(voices[v])<59
                        clef=SubElement(attr,'clef')
                        tag(clef,'sign','F' if bass else 'G')
                        tag(clef,'line',4 if bass else 2)
                note=SubElement(measure,'note')
                rest=time<t
                if rest: SubElement(note,'rest')
                else:
                    pitch=SubElement(note,'pitch')
                    tag(pitch,'step',token[0])
                    tag(pitch,'alter',token[1])
                    tag(pitch,'octave',token[2])
                left=min((t if rest else t+d)-time,bar-time%bar)
                length=1<<(left.bit_length()-1)
                tag(note,'duration',length)
                ties=[]
                if time>t: ties.append('stop')
                if not rest and time+length<t+d: ties.append('start')
                for kind in ties: SubElement(note,'tie',type=kind)
                tag(note,'type',{1:'whole',2:'half',4:'quarter',8:'eighth',16:'16th',32:'32nd'}[bar//length])
                if ties:
                    symbols=SubElement(note,'notations')
                    for kind in ties: SubElement(symbols,'tied',type=kind)
                time+=length
    ElementTree(doc).write(folder/(name+'.musicxml'),encoding='utf-8',xml_declaration=True)
    jobs.append({'in':name+'.musicxml','out':[name+'.pdf',name+'.mid',name+'.png',name+'-check.musicxml']})
(folder/'jobs.json').write_text(json.dumps(jobs))
if '--check' not in sys.argv:
    subprocess.run(['C:/Program Files/MuseScore 4/bin/MuseScore4.exe','-j','jobs.json'],cwd=folder,check=True,
                   creationflags=subprocess.CREATE_NO_WINDOW)
for name,voices in scores.items():
    bar=8 if name in ('Breaks','Nested') else 32
    parts=parse(folder/(name+'-check.musicxml')).findall('part')
    assert len(parts)==len(voices)
    for part,v in zip(parts,sorted(voices,reverse=True)):
        written=[]
        for note in part.findall('measure/note'):
            pitch=note.find('pitch')
            if pitch is None or note.find("tie[@type='stop']") is not None: continue
            written.append((pitch.findtext('step'),int(pitch.findtext('alter','0')),int(pitch.findtext('octave'))))
        assert written==[x[3] for x in voices[v]],(name,v)
    mid=mido.MidiFile(folder/(name+'.mid'))
    tracks=[]
    for track in mid.tracks:
        clock=0
        notes=[]
        on={}
        for e in track:
            clock+=e.time
            tick=clock*bar/(4*mid.ticks_per_beat)
            if e.type=='note_on' and e.velocity: on[e.note]=tick
            elif e.type in ('note_on','note_off'):
                start=on.pop(e.note)
                notes.append((start,tick-start,e.note))
        assert not on
        if notes: tracks.append(notes)
    assert len(tracks)==len(voices)
    for track,v in zip(tracks,sorted(voices,reverse=True)):
        assert len(track)==len(voices[v]),(name,v,len(track),len(voices[v]))
        for (a,b,k),(t,d,p,_) in zip(track,voices[v]):
            assert a==t and k==p and abs(b-d)<=max(.12,d*.15),(name,v,a,b,k,t,d,p)
    print(name,sum(map(len,tracks)))
