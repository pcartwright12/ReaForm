"""Join checked alternatives without suggesting unverified settings."""
import csv
from html import escape
from pathlib import Path

def read(name):
    with Path(f'output/pair-{name}.tsv').open() as f:
        rows=list(csv.DictReader(f,delimiter='\t'))
    return {tuple(row[k] for k in ('mode','pair','cf','moving')):row for row in rows}

verified=read('verified')
joint=read('joint')
ranges=read('minima')
rhythms=read('rhythms')
extra=read('combinations')
wide=read('joint-ranges')
modal=read('phrygian')
fixed=read('phrygian-ranges')
assert modal.keys()=={k for k in verified if k[0]=='phrygian'} and fixed.keys()<=modal.keys()
assert len(verified)==101 and verified.keys()==joint.keys()==ranges.keys()==rhythms.keys()
body=[]
for key,row in verified.items():
    mode,pair,cf,moving=key
    opts=row['verified_options'].split(',')
    limits=ranges[key]
    pitch='—'
    if 'range' in opts:
        pitch=f"{limits['low']}–{limits['high']} (+{limits['minimum']})"
    rhythm='—'
    if 'rhythm' in opts:
        rhythm='Break at '+rhythms[key]['verified']
    choices=[]
    if 'plan' in opts:
        choices.append(('Original limits',joint[key]['cantus']))
    if 'plan+rhythm' in opts:
        choices.append(('Break at '+extra[key]['option'],extra[key]['cantus']))
    if 'plan+range' in opts:
        choices.append(('41–'+wide[key]['high']+' (+'+wide[key]['minimum']+')',wide[key]['cantus']))
    assert bool(choices)==(mode!='phrygian')
    if key in modal:
        option=modal[key]
        if option['plan']=='original':
            pitch='41–79 (unchanged)'
        else:
            assert option['plan']=='joint'
            choices.append((f"{option['low']}–{option['high']}",option['cantus']))
        if key in fixed:
            limits=fixed[key]
            pitch=f"{limits['low']}–{limits['high']} (+{limits['minimum']})"
    plan='<br>'.join(f'<details><summary>{escape(label)}</summary>{escape(notes)}</details>' for label,notes in choices)
    flags='fixed' if pitch!='—' or rhythm!='—' else 'new'
    assert flags=='fixed' or choices
    body.append(f'<tr data-kind="{flags}" data-pair="{pair}" data-mode="{mode}">'
                f'<td>C {mode}</td><td>{pair}</td><td>{cf}</td><td>{moving}</td><td>{pitch}</td>'
                f'<td>{rhythm}</td><td>{plan or "—"}</td></tr>')
page="""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Chapter 9 · Verified alternatives</title>
<style>
body{margin:4% auto;padding:0 4%;max-width:1160px;background:#f7f5ee;color:#203837;font:16px/1.52 system-ui}
h1{font:normal clamp(34px,5vw,54px) Georgia;margin:12px 0}p{max-width:82ch}
strong,summary{color:#924921}select{font:inherit;padding:6px;margin:4px 12px 4px 0;background:white;border:1px solid #adbbb4;border-radius:5px}
table{width:100%;border-collapse:collapse;white-space:nowrap}th,td{padding:9px;border-bottom:1px solid #bbc7ba;text-align:left}
thead{position:sticky;top:0;background:#234844;color:white}section{overflow:auto;max-height:62vh;margin-top:14px}
summary{cursor:pointer}details{font-variant-numeric:tabular-nums}tr:nth-child(even){background:#efeee6}
</style><strong>REAFORM / CHAPTER 9</strong><h1>Verified alternatives</h1>
<p>All 101 cases have a verified alternative. 54 can retain their cantus. The other 47 use a new line among the options tested. Ranks run from 1 (lowest) to 3 (highest). Moving is the rank assigned the first species in the pair.</p>
<p><strong>All C Phrygian rows require Phrygian cadence.</strong> Enable it on Combined species and on the cantus card if planning a new line. Match limits on both cards. <a href="pair-phrygian.tsv">Inspect the closing chords</a>.</p>
<p>For the original cantus, use either the minimum MIDI range shown or the tie break at the original limits of 41–79. A dash means no verified option. Expand a new plan to see the cantus pitches. Use automatic cadence direction and joint search. All changes are opt-in.</p>
<select id="kind" aria-label="Outcome"><option value="">All outcomes</option><option value="fixed">Can retain cantus</option><option value="new">New line only</option></select>
<select id="pair" aria-label="Pair"><option value="">All pairs</option></select>
<select id="mode" aria-label="Mode"><option value="">All modes</option></select>
<output></output>
<section><table><thead><tr><th>Mode</th><th>Pair</th><th>Cantus</th><th>Moving</th><th>Original · range</th><th>Original · rhythm</th><th>New cantus</th></tr></thead><tbody>
""" + '\n'.join(body) + """
</tbody></table></section>
<script>
const rows=[...document.querySelectorAll('tbody tr')], filters=[...document.querySelectorAll('select')];
function apply(){
 for(const r of rows) r.hidden=filters.some(f=>f.value && f.value!==r.dataset[f.id]);
 document.querySelector('output').textContent=rows.filter(r=>!r.hidden).length+' cases';
}
for(const f of filters){
 if(f.id!=='kind') for(const k of [...new Set(rows.map(r=>r.dataset[f.id]))].sort()) f.add(new Option(k,k));
 f.onchange=apply;
}
apply()
</script></html>"""
Path('output/pair-options.html').write_text(page,encoding='utf8')
