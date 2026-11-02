from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
out=root/'screenshots'
errors=[]
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--enable-unsafe-swiftshader','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='reduce')
    page=context.new_page()
    page.on('pageerror',lambda e:errors.append(str(e)))
    def ready(query):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='domcontentloaded')
        page.wait_for_function("document.documentElement.dataset.ready==='true' && document.documentElement.dataset.petRigsReady==='true'")
        page.evaluate('document.fonts.ready')
        page.evaluate('window.CycleCareNatural?Promise.all([...CycleCareNatural.instances].map(x=>x.ready)):Promise.resolve()')
        page.wait_for_timeout(80)
    ready('?screen=home')
    affected=page.evaluate("Object.entries(SCREENS).filter(([name,render])=>render().includes('data-pet-art')).map(([name])=>name)")
    for theme in ['light','dark']:
        for screen in affected:
            ready('?screen='+screen+'&theme='+theme)
            page.screenshot(path=str(out/f'{screen}-{theme}.png'))
    for board,file,width in [('core','01-everyday-light',1900),('dark','02-dark',1900),('pets','03-pets',1500),('pet-motion','13-pet-motion',1500)]:
        page.set_viewport_size({'width':width,'height':1100})
        ready('?board='+board)
        page.screenshot(path=str(out/(file+'.png')),full_page=True)
    browser.close()
assert not errors,errors
(out/'rig-export-checks.json').write_text(json.dumps({'refreshed_screens':affected,'exports':len(affected)*2,'errors':errors},indent=2))
print(json.dumps({'refreshed':affected,'exports':len(affected)*2,'errors':errors}))
