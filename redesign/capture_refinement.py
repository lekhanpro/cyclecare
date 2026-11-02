from pathlib import Path
from playwright.sync_api import sync_playwright
import json
ROOT=Path(__file__).parent
OUT=ROOT/'screenshots'
OUT.mkdir(exist_ok=True)
errors=[]
BASE='http://127.0.0.1:4178/'
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='reduce')
    page=context.new_page()
    page.on('pageerror',lambda e:errors.append(str(e)))
    def ready(url):
        page.goto(BASE+url,wait_until='networkidle')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
        page.evaluate('document.fonts.ready')
        page.locator('img').evaluate_all("imgs=>Promise.all(imgs.map(i=>i.decode().catch(()=>null)))")
    ready('?board=all')
    names=page.evaluate('Object.keys(SCREENS)')
    for theme in ['light','dark']:
        for name in names:
            ready('?screen='+name+'&theme='+theme)
            page.screenshot(path=str(OUT/f'{name}-{theme}.png'))
            bad=page.evaluate('document.body.scrollWidth>innerWidth')
            broken=page.locator('img').evaluate_all('imgs=>imgs.some(i=>!i.complete||!i.naturalWidth)')
            if bad or broken:errors.append(f'{name}/{theme}: overflow={bad}, broken={broken}')
            print(name,theme,flush=True)
    ready('?screen=home')
    page.locator('.phone .content').evaluate('el=>{el.style.height="auto";el.style.overflow="visible"}')
    page.locator('.phone').evaluate('el=>{el.style.height="auto";el.style.paddingBottom="84px";el.style.overflow="visible"}')
    page.screenshot(path=str(OUT/'home-complete-light.png'),full_page=True)
    for board,file,width in [('core','01-everyday-light',1900),('dark','02-dark',1900),('onboarding','03-onboarding',1550),('care','04-care',1550),('privacy','05-privacy',1550),('states','06-states',1550),('pets','07-pets',1550),('icons','08-icons',1550),('all','10-every-page',1550)]:
        page.set_viewport_size({'width':width,'height':1100})
        ready('?board='+board)
        page.screenshot(path=str(OUT/(file+'.png')),full_page=True)
    page.set_viewport_size({'width':390,'height':844})
    for group in page.evaluate('LOG_REDESIGN_CATALOG.groups.map(g=>g.id)'):
        ready('?screen=log')
        page.evaluate('(group)=>{logReviewState.expanded=new Set([group]);document.querySelector(".phone .content").innerHTML=refinedLog();document.querySelector(`[data-log-group="${group}"]`).scrollIntoView({block:"start"})}',group)
        page.screenshot(path=str(OUT/f'log-group-{group}.png'))
    # All secondary pages also get contact-sheet boards in groups of four.
    for start in range(21,len(names),4):
        group=names[start:start+4]
        page.set_viewport_size({'width':1550,'height':1100})
        ready('?board=core')
        page.evaluate('(group)=>{document.querySelector("#app").innerHTML=galleryHeader("all")+`<div class="board secondary-screen">${group.map(n=>`<figure class="device">${phone(n)}<figcaption><strong>${titles[n]?.[1]||n}</strong></figcaption></figure>`).join("")}</div>`}',group)
        page.screenshot(path=str(OUT/f'detail-board-{start:02}.png'),full_page=True)
    (OUT/'render-checks.json').write_text(json.dumps({'screen_designs':len(names),'individual_exports':len(names)*2,'themes':['light','dark'],'screens':names,'errors':errors,'reduced_motion_for_still_exports':True},indent=2))
    print(json.dumps({'screen_designs':len(names),'errors':errors}),flush=True)
    browser.close()
