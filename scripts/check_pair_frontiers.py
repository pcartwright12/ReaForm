"""Independent necessary-condition check for the 180 fixed Chapter 9 studies.
No Lua predicates, search code or candidate lists. Drop interval-run and
consecutive-incomplete limits: an empty frontier still proves impossibility.
"""
import csv
from functools import lru_cache
from itertools import product
from pathlib import Path

SCALES = dict(major=(0,2,4,5,7,9,11), minor=(0,2,3,5,7,8,10),
              dorian=(0,2,3,5,7,9,10), phrygian=(0,1,3,5,7,8,10),
              lydian=(0,2,4,6,7,9,11), mixolydian=(0,2,4,5,7,9,10))
TRIADS = {(3,7),(4,7),(3,8),(4,9),(3,9)}
CONSONANT = {0,3,4,7,8,9}

def con(a,b):
    return abs(b-a)%12 in CONSONANT

@lru_cache(None)
def shape(chord):
    pitches = [p for p in chord if p]
    if len(pitches)==2:
        return 'pair' if con(*pitches) else None
    bass,mid,high=pitches
    upper=tuple(sorted(((mid-bass)%12,(high-bass)%12)))
    if upper in TRIADS:
        return 'sixth' if upper[1]>=8 else 'triad'
    if upper[0] in (0,upper[1]) and upper[1] in CONSONANT:
        return 'octaves' if not upper[1] else 'partial'
    return None

def tonic(chord):
    pcs=[p%12 for p in chord if p]
    return pcs[0]==0 and all(p in (0,3,4,7) for p in pcs) and len(set(pcs))==len(pcs)-pcs.count(0)+1

@lru_cache(250000)
def motion(a,b,only_parallel=False):
    d=[y-x for x,y in zip(a,b)]
    all_present=all(a) and all(b)
    for i,j in ((0,1),(1,2),(0,2)):
        if not (a[i] and a[j] and b[i] and b[j]): continue
        after=(b[j]-b[i])%12
        if d[i]*d[j]>0 and after in (0,7):
            if (a[j]-a[i])%12==after: return False
            if all_present and not only_parallel:
                if j-i==2 or d[3-i-j]*d[i]>=0 or j==2 and abs(d[j])>2: return False
    return (only_parallel or not all_present or min(d)<=0<=max(d)
            or shape(a)==shape(b)=='sixth')

def grids(pair):
    # Quarter-note units. Fourth species enters after two quarters.
    for v,kind in enumerate(map(int,pair.split('+'))):
        times={}
        for bar in range(9):
            if kind==4:
                times[4*bar+2]=4 if bar<8 else 2
            else:
                if kind==2 or kind==5 and bar in (0,8): cell=(2,2)
                elif kind==5 and bar%2==v: cell=(2,1,1)
                else: cell=(1,1,1,1)
                t=bar*4
                for dur in cell:
                    times[t]=dur
                    t+=dur
        times[36]=4
        yield times

def suspension(a,b,support):
    if not 1<=a-b<=2: return False
    x,y=abs(a-support)%12,abs(b-support)%12
    if support>a: return x in (1,2) and y in (3,4)
    return ((x in (10,11) and y in (8,9)) or (x==5 and y in (3,4))
            or (a-support>12 and x in (1,2) and y==0))

def check(mode,pair,f,x,cf,low=41,high=79,structural=False):
    scale=SCALES[mode]
    assert len(cf)==10
    y=3-f-x
    gx,gy=grids(pair)
    kinds=dict(zip((x,y),map(int,pair.split('+'))))
    ticks=sorted(set(gx)|set(gy)|set(range(0,37,4)))
    letters={p:i for i,p in enumerate(scale)}
    letters[11]=6

    @lru_cache(None)
    def melodic(a,b):
        if not a or a==b: return True
        steps=abs((b//12-a//12)*7+letters[b%12]-letters[a%12])
        delta=abs(a-b)-12*(steps//7)-SCALES["major"][steps%7]
        return delta==0 or delta==-1 and steps%7 in (1,2,5,6)

    def rows(t):
        notes=[p for p in range(low,high+1) if p%12 in scale or t//4==8 and p%12==11]
        for u,v in product(notes,[0] if t<min(gy) else notes):
            a=[0]*3
            a[f],a[x],a[y]=cf[t//4],u,v
            b=tuple(a)
            sounding=[p for p in b if p]
            if sounding!=sorted(sounding): continue
            if t not in (0,36) and len(set(sounding))!=len(sounding): continue
            if sum(p%12==11 for p in sounding)>1: continue
            form=shape(b)
            if t in (0,36) and not tonic(b): continue
            if t==ticks[-2] and (form not in ('sixth','triad') or not {2,11}.issubset({p%12 for p in b})): continue
            if t not in (0,36) and form=='octaves': continue
            if v and gx.get(t)==gy.get(t) and not con(u,v): continue
            if t%4==0 and any(k in (2,3) and not con(b[w],b[f]) for w,k in kinds.items()): continue
            if not form:
                if not v or t>=ticks[-2]: continue
                if t%4==0:
                    if t==0 or kinds[y]!=4 or not con(u,b[f]): continue
                elif kinds[y]==4 and (t%4>=2 or not con(v,b[f])): continue
                elif con(u,b[f]) and con(v,b[f]) and (pair!='2+3' or con(u,v)): continue
            yield b

    # Retain the sounding chord, last downbeat and both incoming melodic
    # intervals. Propagate all reachable states one attack at a time.
    def intervals(b):
        return tuple((letters[b[j]%12]-letters[b[i]%12])%7 if b[i] and b[j] else -1
                     for i,j in ((0,1),(1,2),(0,2)))
    def incomplete(b):
        return shape(b) in ('partial','octaves')
    states={(b,b,0,0,(1,1,1),int(incomplete(b))) for b in rows(0)}
    for prev,t in zip(ticks,ticks[1:]):
        options=list(rows(t))
        following=set()
        attacks={x:gx.get(t),y:gy.get(t)}
        down=t%4==0
        suspended=down and kinds[y]==4 and t!=36
        cache={}
        def outgoing(a):
            for b in options:
                if any(b[w]!=a[w] if not attacks[w] else
                       a[w] and abs(b[w]-a[w]) not in (1,2,3,4,5,7,8,9,12) for w in (x,y)): continue
                if any(a[w] and b[w+1] and a[w]>b[w+1] or
                       b[w] and a[w+1] and b[w]>a[w+1] for w in (0,1)): continue
                if not motion(a,b) or any(not melodic(p,q) for p,q in zip(a,b)): continue
                if t==36 and any(p%12==11 and q!=p+1 for p,q in zip(a,b)): continue
                if suspended and not shape(b) and not shape(a): continue
                if not shape(b) and not down:
                    if any(not con(b[w],b[f]) and attacks[w] and abs(b[w]-a[w])>2 for w in (x,y)): continue
                    if pair=='2+3':
                        if t%4==2 and not con(b[x],b[f]) and not con(b[x],b[y]): continue
                        if con(b[x],b[f]) and abs(b[y]-a[y])>2: continue
                yield b
        for a,accent,dx,dy,runs,partials in states:
            if a not in cache: cache[a]=list(outgoing(a))
            for b in cache[a]:
                if down and not motion(accent,b,suspended): continue
                if kinds[y]==4 and attacks[y] and t>2 and t<36 and not shape(accent):
                    if not shape(b) or a[y]-b[y] not in (1,2): continue
                if pair=='2+3' and prev%4==2 and not shape(a) and con(a[x],a[f]):
                    if (b[y]-a[y])*dy<=0 or abs(b[y]-a[y])>2: continue
                for w,d in ((x,dx),(y,dy)):
                    if not attacks[w] or not a[w] or con(a[w],a[f]): continue
                    step=b[w]-a[w]
                    if not con(b[w],b[f]) or abs(step)>2: break
                    if kinds[w]==4:
                        if not suspension(a[w],b[w],a[f]): break
                    elif not (1<=abs(d)<=2 and (step*d>0 or kinds[w]!=2 and step==-d)): break
                else:
                    counts,inc=runs,partials
                    if structural and down:
                        counts=tuple(n+1 if x0==x1 else 1 for n,x0,x1 in
                                     zip(runs,intervals(accent),intervals(b)))
                        inc=partials+1 if incomplete(b) else 0
                        if max(counts)>3 or (t!=36 and inc>2): continue
                    following.add((b,b if down else accent,
                                   b[x]-a[x] if attacks[x] else dx,b[y]-a[y] if attacks[y] and a[y] else dy,
                                   counts,inc))
        states=following
        if not states: return t
    return None

if __name__=='__main__':
    current={}
    with Path('output/pair-matrix-current.tsv').open() as src:
        for mode,pair,cf,mv,status in csv.reader(src,delimiter='\t'):
            assert status=='pass' or 'No legal paired path' in status, status
            current[mode,pair,cf,mv]=status=='pass'
    assert len(current)==180
    with Path('output/pair-proof.tsv').open() as src, Path('output/pair-frontiers.tsv').open('w') as out:
        out.write('mode\tpair\tcf\tmoving\tfirst_empty_quarter\tbefore\tverdict\tbar\tquarter\n')
        for row in csv.DictReader(src,delimiter='\t'):
            mode,pair,cf,mv=[row[k] for k in ('mode','pair','cf','moving')]
            empty=check(mode,pair,int(cf)-1,int(mv)-1,list(map(int,row['cantus'].split(','))))
            assert (empty is None)==(row['result']=='pass')==current.pop((mode,pair,cf,mv)),row
            bar,quarter='-','-'
            if empty is None:
                verdict='preserved' if row['before']=='pass' else 'recovered'
            else:
                bar,quarter=1+empty//4,1+empty%4
                if row['result']=='domain':
                    verdict='empty cadence domain'
                else:
                    verdict='no reachable continuation'
            print(mode,pair,cf,mv,empty if empty is not None else 'reachable',row['before'],
                  verdict,bar,quarter,file=out,sep='\t')
    assert not current, "Incomplete coverage"
    print("All 180 results agree")
