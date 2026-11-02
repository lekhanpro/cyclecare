"""Capture a public competitor app on the isolated research emulator. No account data."""
from pathlib import Path
import subprocess, sys, json, time, re, xml.etree.ElementTree as ET
ADB='D:/AndroidSdk/platform-tools/adb.exe'
DEVICE='emulator-5554'
ROOT=Path(__file__).parent/'references/my-calendar-emulator'
ROOT.mkdir(parents=True,exist_ok=True)
def adb(*args, binary=False):
    r=subprocess.run([ADB,'-s',DEVICE,*args],capture_output=True,timeout=45)
    if r.returncode: raise RuntimeError(r.stderr.decode(errors='replace'))
    return r.stdout if binary else r.stdout.decode(errors='replace').strip()
def dump():
    adb('shell','uiautomator','dump','/sdcard/cyclecare-research-ui.xml')
    raw=adb('shell','cat','/sdcard/cyclecare-research-ui.xml')
    return ET.fromstring(raw),raw
def center(n):
    x1,y1,x2,y2=map(int,re.findall(r'\d+',n.get('bounds','')))
    return str((x1+x2)//2),str((y1+y2)//2)
def log(record):
    with (ROOT/'capture-events.jsonl').open('a',encoding='utf8') as f:f.write(json.dumps(record)+'\n')
action=sys.argv[1]
if action=='snap':
    name=sys.argv[2]
    tree,raw=dump()
    (ROOT/(name+'.xml')).write_text(raw,encoding='utf8')
    (ROOT/(name+'.png')).write_bytes(adb('exec-out','screencap','-p',binary=True))
    nodes=[{'text':n.get('text'),'desc':n.get('content-desc'),'id':n.get('resource-id'),'bounds':n.get('bounds'),'click':n.get('clickable'),'class':n.get('class')} for n in tree.iter('node') if n.get('text') or n.get('content-desc') or n.get('class','').endswith('EditText')]
    print(json.dumps([{'label':(n['text'] or n['desc'] or n['class'])[:100],'id':n['id'],'bounds':n['bounds']} for n in nodes if not n['id'].startswith('calendar_day_')],ensure_ascii=False))
    log({'action':'capture','name':name,'image':name+'.png','xml':name+'.xml','timestamp':time.time()})
elif action=='tap':
    wanted=sys.argv[2]
    tree,raw=dump()
    found=[n for n in tree.iter('node') if wanted in [n.get('text'),n.get('content-desc'),n.get('resource-id')]]
    if not found: raise RuntimeError('No exact UI match: '+wanted)
    n=found[int(sys.argv[3]) if len(sys.argv)>3 else 0]
    x,y=center(n)
    print('Tap observed control',wanted,x,y)
    print(adb('shell','input','tap',x,y))
    log({'action':'tap','target':wanted,'bounds':n.get('bounds'),'timestamp':time.time()})
elif action=='input':
    tree,raw=dump()
    if not any(n.get('focused')=='true' and n.get('class','').endswith('EditText') for n in tree.iter('node')):raise RuntimeError('No focused text field')
    print(adb('shell','input','text',sys.argv[2].replace(' ','%s')))
elif action=='back': print(adb('shell','input','keyevent','4'))
elif action=='scroll':
    dump()
    if len(sys.argv)>2 and sys.argv[2]=='up': print(adb('shell','input','swipe','360','400','360','1250','650'))
    else: print(adb('shell','input','swipe','360','1250','360','400','650'))
elif action=='record':
    name=sys.argv[2]
    path=f'/sdcard/{name}.mp4'
    subprocess.Popen([ADB,'-s',DEVICE,'shell','screenrecord','--bit-rate','2500000','--time-limit','180',path],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,creationflags=subprocess.CREATE_NO_WINDOW)
    (ROOT/'active-recording.json').write_text(json.dumps({'name':name,'device_path':path}))
    print('Recording',name)
elif action=='stop':
    active=json.loads((ROOT/'active-recording.json').read_text())
    try: ids=adb('shell','pidof','screenrecord').split()
    except RuntimeError: ids=[]
    for pid in ids: adb('shell','kill','-2',pid)
    time.sleep(1)
    print(adb('pull',active['device_path'],str(ROOT/(active['name']+'.mp4'))))
    log({'action':'recording','file':active['name']+'.mp4','timestamp':time.time()})
