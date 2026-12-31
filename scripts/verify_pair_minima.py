"""Independent lower bounds for the reported fixed-cantus minimum edits."""
import csv
from pathlib import Path
from check_pair_frontiers import check

def rows(name):
    with Path('output/pair-'+name+'.tsv').open() as src:
        for row in csv.DictReader(src,delimiter='\t'):
            yield (row['mode'],row['pair'],int(row['cf'])-1,int(row['moving'])-1),row

source=dict(rows('proof'))
verified=0
for key,row in rows('minima'):
    if not row['minimum'].isdigit():
        continue
    cost=int(row['minimum'])
    low,high=int(row['low']),int(row['high'])
    assert cost==41-low+high-79 and low<=41 and high>=79
    pitches=list(map(int,source[key]['cantus'].split(',')))
    assert check(*key,pitches,low,high) is None,key
    # Any cheaper box fits in at least one box costing exactly cost-1.
    # An outside cantus bounds both added voices on its own side.
    f=key[2]
    splits=[0] if f==0 else [cost-1] if f==2 else range(cost)
    for down in splits:
        assert check(*key,pitches,41-down,79+cost-1-down,structural=True) is not None,(key,down)
    verified+=1
print('Independent minimum bounds',verified)
