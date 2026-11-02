from pathlib import Path
import json,re
root=Path(__file__).parent
d=json.loads((root/'logging-catalog.json').read_text())['counts']
r=json.loads((root/'screenshots/render-checks.json').read_text())
for name in ['finish_handoff.py','REDESIGN.md','README.md','CURRENT_COVERAGE.md']:
    p=root/name
    s=p.read_text(encoding='utf8')
    s=re.sub(r'\b(?:140|165|169|204)\b(?= (?:choices|selectable choices|options))',str(d['options']),s)
    s=re.sub(r'\b(?:76|101|105|140) (?=planned|proposed)',str(d['planned_options'])+' ',s)
    s=s.replace('60 named screen',str(r['screen_designs'])+' named screen').replace('60 screen designs',str(r['screen_designs'])+' screen designs').replace('60 designs',str(r['screen_designs'])+' designs').replace('120 individual',str(r['individual_exports'])+' individual')
    p.write_text(s,encoding='utf8')
p=root/'pages-refinement.js'
s=p.read_text(encoding='utf8').replace('12 groups · 36 fields · 140 choices',f"12 groups · 36 fields · {d['options']} choices")
p.write_text(s,encoding='utf8')
print('Updated totals:',d['options'],'choices,',r['screen_designs'],'screens')
