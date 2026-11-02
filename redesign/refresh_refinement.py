from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
out=root/'screenshots'
errors=[]
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='reduce')
    page=context.new_page()
    page.on('pageerror',lambda e:errors.append(str(e)))
    def ready(query):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='networkidle')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
        page.evaluate('document.fonts.ready')
        page.locator('img').evaluate_all("imgs=>Promise.all(imgs.map(i=>i.decode().catch(()=>null)))")
    ready('?board=all')
    names=page.evaluate('Object.keys(SCREENS)')
    old=json.loads((out/'render-checks.json').read_text())
    changed=list(dict.fromkeys(['calendar','log','screening']+[n for n in names if n not in old['screens']]))
    for theme in ['light','dark']:
        for n in changed:
            ready('?screen='+n+'&theme='+theme)
            if page.evaluate('document.body.scrollWidth>innerWidth'):errors.append(n+' overflow')
            page.screenshot(path=str(out/f'{n}-{theme}.png'))
    for board,file,width in [('core','01-everyday-light',1900),('dark','02-dark',1900),('all','10-every-page',1550),('logging','11-logging-library',1550)]:
        page.set_viewport_size({'width':width,'height':1100})
        ready('?board='+board)
        page.screenshot(path=str(out/(file+'.png')),full_page=True)
    page.set_viewport_size({'width':390,'height':844})
    for group in page.evaluate('LOG_REDESIGN_CATALOG.groups.map(g=>g.id)'):
        ready('?screen=log&group='+group)
        page.locator('[data-log-group]').evaluate_all('(els,g)=>els.forEach(el=>{if(el.dataset.logGroup!==g)el.style.display="none"})',group)
        page.locator('.phone .content').evaluate('el=>{el.style.height="auto";el.style.overflow="visible";el.style.paddingBottom="20px"}')
        page.locator('.phone').evaluate('el=>{el.style.height="auto";el.style.paddingBottom="84px";el.style.overflow="visible"}')
        page.locator('.log-sticky').evaluate('el=>{el.style.position="static";el.style.marginTop="20px"}')
        page.screenshot(path=str(out/f'log-group-{group}.png'),full_page=True)
    old.update({'screen_designs':len(names),'individual_exports':len(names)*2,'screens':names,'errors':old['errors']+errors,'refinement_refresh':changed})
    (out/'render-checks.json').write_text(json.dumps(old,indent=2))
    print(json.dumps({'screens':len(names),'refreshed':changed,'errors':errors}))
    browser.close()
