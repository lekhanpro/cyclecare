from pathlib import Path
from playwright.sync_api import sync_playwright
import json

root=Path(__file__).parent
out=root/'screenshots'
motion=root/'motion'
results={'idle':[], 'reactions':[], 'reduced_motion':False,'errors':[]}
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':1280,'height':900},reduced_motion='no-preference',record_video_dir=str(motion/'raw'),record_video_size={'width':1280,'height':900})
    page=context.new_page()
    page.on('pageerror',lambda e:results['errors'].append(str(e)))
    def ready(query):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='domcontentloaded')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
        page.evaluate('document.fonts.ready')
        page.locator('img').evaluate_all('imgs=>Promise.all(imgs.map(i=>i.decode().catch(()=>null)))')
    ready('?board=pets')
    before=page.locator('[data-pet-art]').evaluate_all('els=>els.map(e=>getComputedStyle(e).transform)')
    page.wait_for_timeout(1300)
    after=page.locator('[data-pet-art]').evaluate_all('els=>els.map(e=>getComputedStyle(e).transform)')
    for i,(a,b) in enumerate(zip(before,after)):
        assert a!=b, f'Pet {i} did not move'
        results['idle'].append({'pet':i,'transform_changes':True})
    page.screenshot(path=str(out/'pets-animated-preview.png'),full_page=True)
    page.wait_for_timeout(2200)
    page.set_viewport_size({'width':390,'height':844})
    ready('?screen=home')
    page.locator('[data-pet-hello]').click()
    assert page.locator('.home-hero-pet').evaluate("e=>e.getAnimations().some(a=>a.id==='companion-reaction')")
    results['reactions'].append('Home greeting')
    page.wait_for_timeout(1000)
    ready('?screen=pet')
    for action in ['cuddle','water','feed']:
        page.locator(f'[data-care="{action}"]').click()
        assert page.locator('.pet-main').evaluate("e=>e.getAnimations().some(a=>a.id==='companion-reaction')"),action
        results['reactions'].append(action)
        page.wait_for_timeout(1000)
    page.locator('[data-care="cuddle"]').click()
    page.emulate_media(reduced_motion='reduce')
    page.wait_for_timeout(100)
    assert page.locator('.pet-main').evaluate("e=>e.getAnimations().filter(a=>a.id==='companion-reaction').length===0")
    assert page.locator('.pet-main').evaluate("e=>getComputedStyle(e).animationName==='none'")
    page.locator('[data-care="cuddle"]').click()
    assert page.locator('.pet-main').evaluate("e=>e.getAnimations().filter(a=>a.id==='companion-reaction').length===0")
    results['reduced_motion']=True
    video=page.video.path()
    context.close()
    (motion/'pets-live-motion.webm').write_bytes(Path(video).read_bytes())
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='reduce')
    page=context.new_page()
    page.on('pageerror',lambda e:results['errors'].append(str(e)))
    ready('?screen=home')
    names=page.evaluate('Object.keys(SCREENS)')
    for theme in ['light','dark']:
        for name in names:
            ready('?screen='+name+'&theme='+theme)
            page.screenshot(path=str(out/f'{name}-{theme}.png'))
    for board,file,width in [('core','01-everyday-light',1900),('dark','02-dark',1900),('all','10-every-page',1550),('icons','icons-refined',1280)]:
        page.set_viewport_size({'width':width,'height':1100})
        ready('?board='+board)
        page.screenshot(path=str(out/(file+'.png')),full_page=True)
    page.set_viewport_size({'width':980,'height':800})
    data=json.loads((root/'assets'/'icon-refinement.json').read_text())
    markup='<style>body{margin:0;background:#faf7f2;color:#503549;font:14px sans-serif;padding:36px}h1{font:32px Georgia;margin:0 0 8px}p{color:#82767a}.grid{display:grid;grid-template-columns:repeat(4,1fr);gap:16px;margin-top:30px}.card{background:white;border:1px solid #eee6e3;border-radius:20px;padding:22px}.pair{display:flex;justify-content:space-around;padding:24px 0}.pair span{text-align:center;display:block;color:#897e82;font-size:11px}svg{width:40px;height:40px;display:block;margin:0 0 12px}.pair .after{color:#70435b}</style><h1>A little clearer. A little more character.</h1><p>CycleCare · eight refined icons · 24-unit grid / 1.7 rounded stroke</p><div class="grid">'
    for name,shapes in data.items():
        markup+=f'<div class="card"><strong>{name}</strong><div class="pair">'
        for key in ['before','after']:
            markup+=f'<span class="{key}"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{shapes[key]}</svg>{key.title()}</span>'
        markup+='</div></div>'
    markup+='</div>'
    (root/'icon-refinement.html').write_text('<!doctype html><meta charset="utf-8"><title>CycleCare icon refinement</title>'+markup)
    page.set_content(markup)
    page.screenshot(path=str(out/'icon-refinement-before-after.png'),full_page=True)
    browser.close()
assert not results['errors'],results['errors']
(motion/'pet-motion-checks.json').write_text(json.dumps(results,indent=2))
print(json.dumps({'screens_refreshed':len(names)*2,**results}))
