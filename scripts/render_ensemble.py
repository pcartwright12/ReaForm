"""Render the verified listening set from the local Windows GM DLS bank."""
import argparse
import wave
import numpy as np
from pathlib import Path
import struct,os
bank=(Path(os.environ['WINDIR'])/'System32/drivers/gm.dls').read_bytes()
def chunks(data):
    i=0
    while i+8<=len(data):
        name,n=struct.unpack_from('<4sI',data,i)
        v=data[i+8:i+8+n]
        if name==b'LIST':
            name,v=v[:4],v[4:]
        yield name,v
        i+=8+n+n%2
top=dict(chunks(bank[12:]))
waves=[dict(chunks(v)) for k,v in chunks(top[b'wvpl']) if k==b'wave']
inst={}
for k,v in chunks(top[b'lins']):
    if k!=b'ins ':continue
    d=dict(chunks(v))
    count,b,p=struct.unpack('<III',d[b'insh'])
    if b==0:inst[p]=[dict(chunks(r)) for key,r in chunks(d[b'lrgn']) if key==b'rgn ']

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--balanced",action="store_true",help="Render the second mix in its own folder")
parser.add_argument("--edition",action="store_true",help="Render the anonymous edition comparison")
parser.add_argument("--phrygian",action="store_true",help="Prepare the 45 Chapter 9 takes for REAPER")
parser.add_argument("--whole",action="store_true",help="Render the final six complete exercises")
args=parser.parse_args()
balanced=args.balanced or args.edition or args.phrygian or args.whole
source=Path("output/listening/ensemble")
folder=source.with_name("balanced") if balanced else source
if args.edition:
    folder=source=Path("output/edition-listening")
if args.phrygian:
    folder=source=Path("output/phrygian-listening")
if args.whole:
    folder=source=Path("output/whole-review")
folder.mkdir(exist_ok=True)
rate=32000
# GM program (zero-based), trim in dB, pan and attack in seconds.
colors={"cello":(42,-2,0,.026),"viola":(41,-2,-.38,.022),
        "clarinet":(71,0,.31,.014),"flute":(73,-2,-.12,.018)}
groups={1:["cello"],2:["cello","flute"],3:["cello","clarinet","flute"],
        4:["cello","viola","clarinet","flute"]}
if balanced:
    colors["bassoon"]=(70,-1.5,-.48,.017)
    colors["clarinet"]=(71,0,.4,.014)
    groups[4]=["cello","bassoon","clarinet","flute"]

def gain_db(color,pitch,beats,frames):
    """Playback only. Keep articulation, velocity and note boundaries intact."""
    if color=="flute":
        # Progressive roll-off above B4, with extra room under fast runs.
        return -min(3,max(0,pitch-71)*.35) - (.6 if beats<=.25 else 0)
    if color=="clarinet":
        return min(1.6,max(0,55-pitch)*.22) - min(1.2,max(0,pitch-62)*.24)
    if color=="bassoon" and beats>=1.5:
        return .9*np.sin(np.linspace(0,np.pi,frames))**2
    if color=="cello" and beats<=.5:
        return -.8
    return 0

def sample(program,pitch,n,attack):
    region=next(r for r in inst[program] if r[b'rgnh'][0]<=pitch<=r[b'rgnh'][2])
    w=waves[struct.unpack_from('<I',region[b'wlnk'],8)[0]]
    fmt,channels,sr,_,_,bits=struct.unpack_from('<HHIIHH',w[b'fmt '])
    assert (fmt,channels,bits)==(1,1,16)
    root,cents,_,_,loops,_,_,start,length=struct.unpack_from('<HhiIIIIII',region[b'wsmp'],4)
    assert loops==1 and length>0
    data=np.frombuffer(w[b'data'],dtype='<i2').astype(float)
    loop=data[start:start+length]
    data-=loop.mean()
    data/=np.mean(loop**2)**.5
    t=np.arange(n)
    pos=t*sr/rate*2**((pitch-root+cents/100)/12)
    pos=np.where(pos<start,pos,start+(pos-start)%length)
    i=pos.astype(int)
    j=np.where(i+1==start+length,start,i+1)
    envelope=np.minimum(1,np.minimum(t/(rate*attack),(n-1-t)/(.026*rate)))
    return (data[i]+(pos-i)*(data[j]-data[i]))*envelope

def save(path,mix):
    assert np.max(abs(mix))<1 and np.any(mix)
    with wave.open(str(path),'wb') as f:
        f.setparams((2,2,rate,0,'NONE','NONE'))
        f.writeframes(np.rint(mix*32767).astype('<i2').tobytes())

def frame(beat):
    return round(beat*rate/2)

program={}
for line in (source/'events.tsv').read_text().splitlines():
    name,total,ch,start,duration,key,vel=line.split()
    program.setdefault(name,{}).setdefault(int(ch),[]).append(
        (float(start),float(duration),int(key),int(vel),float(total)))
assert len(program)==(6 if args.whole else 45 if args.phrygian else 12 if args.edition else 31)
with (folder/'levels.tsv').open('w') as log:
    print("study","voice","instrument","active_dBFS","full_dBFS",sep="\t",file=log)
    for name,parts in program.items():
        stems=[]
        for ch,color in enumerate(groups[len(parts)]):
            gm,trim,pan,attack=colors[color]
            y=np.zeros(frame(parts[ch][0][-1]))
            active=0
            for start,length,pitch,velocity,_ in parts[ch]:
                i,j=frame(start),frame(start+length)
                note=sample(gm,pitch,j-i,attack)*velocity/90
                if balanced and len(parts)>1:
                    note*=10**(gain_db(color,pitch,length,j-i)/20)
                y[i:j]+=note
                active+=j-i
            y*=.086*10**(trim/20)
            stem=y[:,None]*np.sqrt([1-pan,1+pan])
            stems.append(stem)
            if args.phrygian or 0<ch<len(parts)-1:
                save(folder/f'{name}-{color}.wav',stem)
            print(name,ch+1,color,round(10*np.log10(y@y/active),2),
                  round(10*np.log10(np.mean(y*y)),2),sep="\t",file=log)
        if not args.phrygian:
            save(folder/f'{name}.wav',sum(stems))
