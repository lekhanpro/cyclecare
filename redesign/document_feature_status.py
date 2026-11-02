from pathlib import Path
import json
root=Path(__file__).parent
d=json.loads((root/'logging-catalog.json').read_text())
s='''# Planned features — implement these before the UI is called functional

The redesigned controls below include features that are **not yet implemented in the Flutter app**. Implement their data model, local persistence, validation, migration, export/restore and meaningful tests first. Then build and connect the approved UI/UX. Keep all future additions consistent with this design and its fluid/reduced-motion behaviour.

“Existing” means the inspected current model or active UI supports that field/choice; it does not mean its new browser control is wired into Flutter. “Planned” means the field or choice needs actual product work. Do not confuse inactive legacy constants with implemented UI.

Current active sources: `tracking_options.dart` (10 moods, 16 symptoms), `cycle_models.dart:DailyLog` (17 persisted fields including date), and the current log screen/custom-tag controller. The JSON catalogue contains precise per-option evidence.

## Required foundations

- Preserve every old record and custom symptom tag when migrating. Do not invent observations for missing fields.
- Make not logged/null, explicit none/zero, and unknown/not sure distinct. Address current default-value ambiguity in pain, water and medication records.
- Add storage and validation for planned body/height, pain location, sleep quality/energy, exercise/nourishment, intimacy/protection/libido, reproductive tests and structured medication/care additions.
- Add expanded options deliberately; preserve backward compatibility and exports. Do not claim expanded legacy lists are already wired.
- Keep sensitive logging and future analyses local by default; implement consent before any explicit sharing.
- Then connect the same accordion, selection summary, icon, date, save/error and reduced-motion patterns across all relevant screens.

## Field status

| Group | Field | Status | Existing / planned choices |
| --- | --- | --- | --- |
'''
for g in d['groups']:
    for f in g['fields']:
        options=f.get('options',[])
        existing=sum(o['implementation']=='implemented' for o in options)
        s+=f"| {g['title']} | {f['label']} (`{f['id']}`) | {f['implementation']} | {existing} / {len(options)-existing} |\n"
s+='\n## Every planned option\n\n'
for g in d['groups']:
    items=[]
    for f in g['fields']:
        planned=[o['label'] for o in f.get('options',[]) if o['implementation']!='implemented']
        if planned:items.append(f"- **{f['label']}:** {', '.join(planned)}.")
    if items:s+='### '+g['title']+'\n\n'+'\n'.join(items)+'\n\n'
s+='## Design and implementation are separate\n\nThe screenshot collection covers all 60 named screen designs and both appearances. It is not a completed Flutter port. Follow [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md), preserve all existing app elements, and update this status as real implementation evidence changes.\n'
(root/'NOT_IMPLEMENTED.md').write_text(s,encoding='utf8')
p=root/'REDESIGN.md'
s=p.read_text(encoding='utf8')
s=s.replace('- [logging-catalog.json](logging-catalog.json):','- [NOT_IMPLEMENTED.md](NOT_IMPLEMENTED.md): human-readable field status and every planned logging addition.\n- [logging-catalog.json](logging-catalog.json):')
p.write_text(s,encoding='utf8')
print('Documented all field statuses and planned options in Markdown.')
