"""Build the offline listening index from the checked take manifest."""
import csv
from pathlib import Path
from html import escape

folder=Path('output/phrygian-listening')
def rows(path):
    with path.open(encoding='utf8') as f:
        return list(csv.DictReader(f,delimiter='\t'))
takes=rows(folder/'key.tsv')
notes=rows(Path('scripts/phrygian_review.tsv'))
assert len(notes)==30 and len(takes)==45
page=['''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ReaForm · Phrygian listening room</title>
<style>
body{max-width:970px;margin:3em auto;padding:0 5%;background:#faf7ee;color:#173b3b;font:17px/1.45 system-ui}
h1,h2{font:normal 2.5em Georgia;margin:.25em 0}h2{font-size:1.55em}
section{border-top:1px solid #b0bbb3;padding:1em 0}
button,select{font:inherit;cursor:pointer;padding:.3em .7em;border-radius:.4em;border:1px solid #658080;background:white;color:inherit;margin:3px}
button.active{background:#155655;color:white}
nav{position:sticky;top:0;background:#faf7ee;border-bottom:2px solid #155655;padding:.5em 0}
strong,small{color:#974429}audio{vertical-align:middle;width:min(100%,330px)}
p{max-width:76ch}details{margin:.5em 0}summary{cursor:pointer}
</style><strong>REAFORM / CHAPTER 9</strong><h1>Phrygian listening room</h1>
<p>30 cases · 45 REAPER mixes · 120 BPM. Each clip lasts five seconds. Select a voice to hear its stem. The first rank is the cello, the second clarinet and the third flute. CF marks the cantus. Limits apply to the two added voices.</p>
<nav><select aria-label="Cases" id="filter"><option value="">All cases</option><option value="ab">15 comparisons</option>
<option>2+4</option><option>3+4</option><option>2+2</option><option>2+3</option><option>5+5</option></select>
<audio id="player" controls></audio> <span id="now"></span></nav>''']
for note in notes:
    i=note['case']
    group=[r for r in takes if r['take'].startswith(i+'-')]
    r=group[0]
    assert note['choice'] in [g['plan'] for g in group]
    page.append(f"""<section id="case{i}" data-pair="{r['pair']}" data-count="{len(group)}">
<h2>{i} &nbsp; {r['pair']} &nbsp; <small>CF {r['cf']} · Moving {r['moving']}</small></h2>""")
    for take in group:
        label={'joint':'New cantus','expanded':'Expanded original','original':'Original'}[take['plan']]
        page.append(f"<div>{label} · {take['low']}–{take['high']} ")
        for voice in ['Mix','Cello','Clarinet','Flute']:
            name=take['take']+('' if voice=='Mix' else '-'+voice.lower())
            assert (folder/(name+'.wav')).is_file()
            page.append(f'<button data-src="{name}.wav">{voice}</button>')
        page.append('</div>')
    pref={'joint':'New cantus','expanded':'Expanded original','original':'Original'}[note['choice']]
    page.append(f"<details><summary>Listening notes</summary><strong>{pref}</strong> · {escape(note['listening_note'])}</details></section>")
page.append('''<script>
const p=document.querySelector('audio'), filter=document.querySelector('select');
for(const b of document.querySelectorAll('button')) b.onclick=()=>{
 document.querySelector('.active')?.classList.remove('active');
 b.classList.add('active'); p.src=b.dataset.src; p.play();
 document.querySelector('#now').textContent=b.dataset.src.slice(0,-4);
};
filter.onchange=()=>{for(const s of document.querySelectorAll('section'))
 s.hidden=filter.value==='ab'?s.dataset.count!=='2':!!filter.value&&filter.value!==s.dataset.pair};
</script></html>''')
(folder/'index.html').write_text('\n'.join(page),encoding='utf8')
