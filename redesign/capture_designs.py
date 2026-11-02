from pathlib import Path
from playwright.sync_api import sync_playwright
import json, sys

ROOT = Path(__file__).parent
OUT = ROOT/'screenshots'
OUT.mkdir(exist_ok=True)
BASE='http://127.0.0.1:4178/'
names=['home','calendar','log','insights','pet','welcome','goals','companions','learn','health','pregnancy','birthcontrol','partner','reminders','settings','lock','empty','success','late','ai','setup']
mode=sys.argv[1] if len(sys.argv)>1 else 'all'
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2)
    page=context.new_page()
    errors=[]
    page.on('pageerror',lambda e:errors.append(str(e)))
    def ready(url):
        page.goto(BASE+url,wait_until='networkidle')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
        page.evaluate('document.fonts.ready')
        page.locator('img').evaluate_all("imgs=>Promise.all(imgs.map(i=>i.decode().catch(()=>null)))")
    if mode in ['all','first']:
        ready('?board=core')
        page.set_viewport_size({'width':1900,'height':1100})
        page.screenshot(path=str(OUT/'01-everyday-light.png'),full_page=True)
        print('Core board captured',flush=True)
    if mode=='first':
        context.close();browser.close();sys.exit(0)
    if mode in ['all','boards']:
        for i,b in enumerate(['dark','onboarding','care','privacy','states','pets','icons','references'],2):
            page.set_viewport_size({'width':1900 if b=='dark' else 1550,'height':1050 if b!='icons' else 1400})
            ready('?board='+b)
            page.screenshot(path=str(OUT/f'{i:02}-{b}.png'),full_page=True)
            print('Board',b,flush=True)
    if mode in ['all','screens']:
        page.set_viewport_size({'width':390,'height':844})
        for theme in ['light','dark']:
            for name in names if theme=='light' else names[:5]:
                ready('?screen='+name+'&theme='+theme)
                page.screenshot(path=str(OUT/f'{name}-{theme}.png'))
                broken=page.locator('img').evaluate_all('imgs=>imgs.filter(i=>!i.complete||!i.naturalWidth).length')
                overflow=page.evaluate('document.body.scrollWidth>innerWidth')
                if broken or overflow: errors.append(f'{name}/{theme}: broken images={broken}; horizontal overflow={overflow}')
                print('Screen',name,theme,flush=True)
    (OUT/'render-checks.json').write_text(json.dumps({'errors':errors,'format':'390x844 @2x','screen_count':26,'sample_data_only':True},indent=2))
    context.close();browser.close()
    print('Complete. Errors:',errors,flush=True)
