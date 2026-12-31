"""Create a separate three-track REAPER review project. Split only its rendered mix."""
import csv, sys, wave
from pathlib import Path
import numpy as np

folder=Path('output/phrygian-listening').resolve()
takes=[r['take'] for r in csv.DictReader((folder/'key.tsv').open(),delimiter='\t')]
assert len(set(takes))==45
colors=['cello','clarinet','flute']
if '--split' not in sys.argv:
    with (folder/'Review.rpp').open('w') as f:
        print('<REAPER_PROJECT 0.1 "7.0" 0',file=f)
        print('  SAMPLERATE 32000 1 0\n  TEMPO 120 4 4',file=f)
        print(f'  RENDER_FILE "{folder}"\n  RENDER_PATTERN "FullMix"\n  RENDER_RANGE 1 0 0 0 0\n  RENDER_FMT 0 2 32000\n  RENDER_TAILFLAG 0\n  <RENDER_CFG\n    ZXZhdxAAAA==\n  >',file=f)
        for i,name in enumerate(takes):
            print(f'  MARKER {i+1} {i*5.5} "{name}" 0 0 1 B 0',file=f)
        for color in colors:
            print(f'  <TRACK\n    NAME "{color.title()}"',file=f)
            for i,name in enumerate(takes):
                assert (folder/f'{name}-{color}.wav').exists()
                print(f'    <ITEM\n      POSITION {i*5.5}\n      LENGTH 5\n      NAME "{name}-{color}"\n      <SOURCE WAVE\n        FILE "{name}-{color}.wav"\n      >\n    >',file=f)
            print('  >',file=f)
        print('>',file=f)
else:
    with wave.open(str(folder/'FullMix.wav')) as f:
        assert f.getparams()[:3]==(2,2,32000),f.getparams()
        for i,name in enumerate(takes):
            f.setpos(i*176000)
            data=f.readframes(160000)
            mix=np.frombuffer(data,'<i2').astype(float)
            ref=np.zeros_like(mix)
            for color in colors:
                with wave.open(str(folder/f'{name}-{color}.wav')) as stem:
                    ref+=np.frombuffer(stem.readframes(160000),'<i2')
            assert len(mix)==320000 and abs(mix).max()<32767 and np.corrcoef(mix,ref)[0,1]>.999,name
            with wave.open(str(folder/f'{name}.wav'),'wb') as out:
                out.setparams((2,2,32000,0,'NONE','NONE'))
                out.writeframes(data)
    print('Verified 45 REAPER mixes against all 135 stems')
