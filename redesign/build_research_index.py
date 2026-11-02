from pathlib import Path
import json,xml.etree.ElementTree as ET,hashlib
root=Path(__file__).parent
out=root/'references/my-calendar-emulator'
titles={
'01-launch':'Welcome / first launch','02-goal':'Privacy consent','03-privacy-selected':'Privacy choices selected','04-onboarding-next':'Onboarding 1 · name','05-name-entered':'Onboarding 1 · fictional name entered','06-goal':'Onboarding 2 · self or partner','07-tracking-goal':'Onboarding 3 · tracking goal','08-age':'Onboarding 4 · last periods','09-cycle-length':'Onboarding 5 · symptom choices','10-symptom-selection':'Onboarding 5 · selected symptom','11-onboarding-stage6':'Onboarding 6 · symptom context','12-reminder-onboarding':'Onboarding 7 · insight introduction','13-onboarding-stage8':'Onboarding 8 · final introduction','14-after-onboarding':'Discreet reminder setup','15-reminder-permission':'Android notification permission','16-first-home':'First-session tutorial','17-calendar-home':'Logging tutorial','18-statistics':'Calendar after tutorial','19-statistics':'Cycle statistics','20-settings':'Settings overview','21-settings-reminders':'Reminder and personal settings','22-cycle-reminder':'Period / fertility / ovulation reminders','23-medication-reminder':'Medication reminder','24-contraception-reminder':'Contraception reminders'}
captures=[]
for png in sorted(out.glob('*.png')):
    xml=png.with_suffix('.xml')
    if not xml.exists():continue
    try:
        t=ET.parse(xml)
        observed=[n.get('text') or n.get('content-desc') for n in t.iter('node') if n.get('text') or n.get('content-desc')]
    except ET.ParseError:continue
    captures.append({'file':png.name,'xml':xml.name,'title':titles.get(png.stem,png.stem.replace('-',' ').replace('_',' ').title()),'observed_labels':observed,'sha256':hashlib.sha256(png.read_bytes()).hexdigest(),'actual_installed_app':True})
recordings=[{'file':p.name,'title':p.stem.replace('-',' ').title(),'bytes':p.stat().st_size} for p in sorted(out.glob('*.mp4')) if p.stat().st_size>1000]
data={'app':'My Period Calendar / Period Tracker and Calendar','package':'com.lbrc.PeriodCalendar','version':'13.4.1','android':'14 (API 34)','device':'Isolated local Android emulator,720×1600','capture_date':'2026-10-31','distribution':'APKPure mirror of signed Google Play split APK; no APKs included in repository','download_url':'https://d.apkpure.net/b/XAPK/com.lbrc.PeriodCalendar?version=latest','signer_sha1':'77c28483f243b695b39a8bf90b55bada95c1f61c','signer_sha256':'626c56a43dab2f279a257008783c7e752d1ad9ad46cfff9fd858ce68d3ff10ab','google_source_stamp':True,'fictional_profile_only':True,'captures':captures,'recordings':recordings,'limitations':['Captures cover the visited onboarding, calendar, statistics, settings, reminders, contraception and logging flows.','Paid, account-gated, advertising variants and every possible data-dependent branch are not presented as fully captured.','See RESEARCH_NOTES.md for exact visited and blocked paths.']}
(out/'manifest.json').write_text(json.dumps(data,indent=2,ensure_ascii=False),encoding='utf8')
print(json.dumps({'captured_states':len(captures),'recordings':len(recordings)}))
