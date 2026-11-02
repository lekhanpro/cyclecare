from pathlib import Path
import json,re
root=Path(__file__).parent
p=root/'logging-catalog.json'
d=json.loads(p.read_text())
native_file='references/my-calendar-emulator/51-daily-log-moods.xml'
candidate=sorted((root/'references/my-calendar-emulator').glob('*mood*.xml'))
if candidate:native_file=str(candidate[0].relative_to(root)).replace('\\','/')
field=next(g for g in d['groups'] if g['id']=='mood')['fields'][0]
additions=[('Sleepy','moodSleepy'),('Exhausted','battery'),('Normal','moodNeutral'),('Depressed','moodSad')]
for label,i in additions:
    if not any(o['label']==label for o in field['options']):field['options'].append({'label':label,'icon':i,'implementation':'planned','source':native_file,'note':'Observed competitor mood label; not a diagnosis. Add explicit local option support before shipping.'})
native_sections={
'General':['Normal','Sleepy','Confident','Surprised','Worried','Stunned','Focused','Accomplished','Smug','Indifferent','Sexy','Assertive','Impatient','Exhausted','Emotional','Pensive','Weird'],
'Positive':['Happy','Excited','Hopeful','Horny','In love','Peaceful','Playful','Proud','Relaxed','Satisfied','Silly','Hyped'],
'Negative':['Jealous','Sad','Tense','Frustrated','Angry','Grumpy','Cranky','Depressed','Disappointed','Tormented','Insecure','Bored','Anxious','Lonely','Panicky','Stressed','Ashamed','Ill']}
native_captures=sorted((root/'references/my-calendar-emulator').glob('6[5-8]*.xml'))
if native_captures:native_file=str(native_captures[-1].relative_to(root)).replace('\\','/')
aliases={'Tense':'Tension'}
icon_for={'Sleepy':'moodSleepy','Normal':'moodNeutral','Confident':'moodFocused','Surprised':'moodExcited','Worried':'moodAnxious','Stunned':'moodNeutral','Focused':'moodFocused','Accomplished':'trophy','Smug':'moodCalm','Indifferent':'moodNeutral','Sexy':'heart','Assertive':'goalTrack','Impatient':'clock','Exhausted':'battery','Emotional':'moodSad','Pensive':'headache','Weird':'dizzy','Happy':'moodHappy','Excited':'moodExcited','Hopeful':'sun','Horny':'heart','In love':'partner','Peaceful':'moodCalm','Playful':'moodEnergetic','Proud':'medal','Relaxed':'sleep','Satisfied':'moodHappy','Silly':'moodExcited','Hyped':'moodEnergetic','Jealous':'moodIrritable','Sad':'moodSad','Tense':'moodAnxious','Frustrated':'moodIrritable','Angry':'moodIrritable','Grumpy':'moodIrritable','Cranky':'moodIrritable','Depressed':'moodSad','Disappointed':'moodSad','Tormented':'moodAnxious','Insecure':'moodAnxious','Bored':'moodNeutral','Anxious':'moodAnxious','Lonely':'moodSad','Panicky':'moodAnxious','Stressed':'moodAnxious','Ashamed':'moodSad','Ill':'sick'}
icon_for={name:('cuddle' if value=='heart' else 'ovulation' if value=='sun' else value) for name,value in icon_for.items()}
for section,labels in native_sections.items():
    for label in labels:
        canonical=aliases.get(label,label)
        existing=next((o for o in field['options'] if o['label']==canonical),None)
        if not existing:
            existing={'label':canonical,'icon':icon_for[label],'implementation':'planned','source':native_file,'note':'Observed competitor mood label. Subjective self-report, not a clinical diagnosis; implement the local option before release.'}
            field['options'].append(existing)
        existing['nativeMoodSection']=section
for o in field['options']:
    if 'nativeMoodSection' not in o:o['nativeMoodSection']='Negative' if o['label'] in ['Irritable','Stressed','Confusion','Tension'] else 'Positive' if o['label'] in ['Calm','Energetic'] else 'General'
reference=d['referenceCoverage']
if not any(c['native_category']=='Moods' for c in reference['categories']):
    reference['categories'].append({'native_category':'Moods','redesign_groups':['mood'],'source':native_file,'options':[{'native_option':n,'redesign_field':'mood','redesign_option':t,'alias':n!=t,'implementation':'planned'} for n,t in [('Sleepy','Sleepy'),('Exhausted','Exhausted'),('Normal','Normal'),('Tense','Tension'),('Depressed','Depressed')]],'note':'Tense is an explicit documented alias of Tension. These additional rows were observed; remaining mood-editor choices follow the captured evidence and coverage notes.'})
reference['categories']=[c for c in reference['categories'] if c['native_category']!='Moods']+[{'native_category':'Moods','redesign_groups':['mood'],'sections':native_sections,'source':native_file,'options':[{'native_option':n,'redesign_field':'mood','redesign_option':aliases.get(n,n),'alias':n in aliases,'implementation':next(o['implementation'] for o in field['options'] if o['label']==aliases.get(n,n))} for labels in native_sections.values() for n in labels],'note':'All 47 observed native mood labels are mapped. Tense is an explicit alias of Tension; original CycleCare moods are retained.'}]
reference['category_count']=len(reference['categories'])
reference['captures']=list(dict.fromkeys(reference['captures']+[native_file]+[str(p.relative_to(root)).replace('\\','/') for p in native_captures]))
options=[o for g in d['groups'] for f in g['fields'] for o in f.get('options',[])]
d['counts'].update({'options':len(options),'implemented_options':sum(o['implementation']=='implemented' for o in options),'planned_options':sum(o['implementation']!='implemented' for o in options)})
d['counts'].update({'native_categories_covered':len(reference['categories']),'native_symptom_categories_covered':9,'native_mood_options_mapped':47})
p.write_text(json.dumps(d,indent=2,ensure_ascii=False),encoding='utf8')
p=root/'logging-refinement.js'
s=p.read_text(encoding='utf8')
start=s.index('const LOG_REDESIGN_CATALOG =')
end=s.index('\n',start)
s=s[:start]+'const LOG_REDESIGN_CATALOG = '+json.dumps(d,ensure_ascii=False)+';'+s[end:]
if 'function logOptionsMarkup' not in s:
    s=s.replace('function logField(field)', '''function logOptionsMarkup(field,shown,showAll){if(field.id!=='mood'||!showAll)return shown.map(o=>logTile(field,o)).join('');return [['General','Everyday feelings'],['Positive','Uplifting feelings'],['Negative','Difficult feelings']].map(([key,title])=>{const options=shown.filter(o=>o.nativeMoodSection===key);return options.length?`<h4 class="lr-option-subheading">${title}</h4>${options.map(o=>logTile(field,o)).join('')}`:'';}).join('');}
function logField(field)''')
    s=s.replace("${shown.map(o=>logTile(field,o)).join('')}","${logOptionsMarkup(field,shown,showAll)}")
p.write_text(s,encoding='utf8')
for name in ['finish_handoff.py','REDESIGN.md','README.md','CURRENT_COVERAGE.md','pages-refinement.js']:
    p=root/name;s=p.read_text(encoding='utf8')
    s=re.sub(r'\b(?:140|165|169|204)\b(?= (?:choices|selectable choices|options))',str(d['counts']['options']),s)
    s=re.sub(r'\b(?:76|101|105|140) (?=planned|proposed)',str(d['counts']['planned_options'])+' ',s)
    p.write_text(s,encoding='utf8')
p=root/'SCREEN_INVENTORY.md'
s=p.read_text(encoding='utf8').replace('60 actual screen designs and 120 light/dark PNG exports','62 actual screen designs and 124 light/dark PNG exports')
p.write_text(s,encoding='utf8')
p=root/'references/my-calendar-emulator/RESEARCH_NOTES.md'
if p.exists():
    s=p.read_text(encoding='utf8').replace('name, tracking goals, age, cycle length, symptom preference, reminder onboarding, remaining eight-stage onboarding flow','name, self/partner role, tracking goal, last-period calendar, symptom preference, insight introductions and reminder onboarding')
    p.write_text(s,encoding='utf8')
print(json.dumps(d['counts']))
