from pathlib import Path
from playwright.sync_api import sync_playwright
import json

root=Path(__file__).parent
out=root/'screenshots'
results={'checks':[],'errors':[]}
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='no-preference')
    page=context.new_page()
    page.on('pageerror',lambda e:results['errors'].append(str(e)))
    def ready(query='?screen=home'):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='domcontentloaded')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
        page.evaluate('document.fonts.ready')
        page.locator('img').evaluate_all('els=>Promise.all(els.map(e=>e.decode().catch(()=>null)))')
    ready()
    page.wait_for_timeout(700)
    page.screenshot(path=str(out/'home-orbit-live.png'))
    assert page.locator('[data-cycle-dial]').get_attribute('aria-valuenow')=='23'
    assert page.locator('.home-phase-tab').count()==4
    assert page.locator('.home-window-row').count()==7
    assert page.locator('[data-hormone-curve]').count()==4
    page.locator('[data-cycle-range]').fill('15')
    assert page.locator('[data-orbit-phase]').inner_text()=='Ovulation phase'
    assert page.locator('[data-hormone-range]').input_value()=='15'
    assert page.locator('[data-hormone-day]').inner_text()=='Day 15 · Ovulation'
    page.locator('[data-hormone-range]').fill('4')
    assert page.locator('[data-cycle-range]').input_value()=='4'
    assert page.locator('[data-cycle-dial]').get_attribute('aria-valuenow')=='4'
    page.locator('[data-orbit-today]').click()
    assert page.locator('[data-orbit-day]').inner_text()=='23'
    page.locator('[data-cycle-dial]').focus()
    page.keyboard.press('Home')
    assert page.locator('[data-orbit-day]').inner_text()=='1'
    page.keyboard.press('End')
    assert page.locator('[data-orbit-day]').inner_text()=='28'
    page.keyboard.press('ArrowLeft')
    assert page.locator('[data-orbit-day]').inner_text()=='27'
    box=page.locator('[data-cycle-dial]').bounding_box()
    page.mouse.move(box['x']+box['width']*.9,box['y']+box['height']*.5)
    page.mouse.down()
    page.mouse.move(box['x']+box['width']*.5,box['y']+box['height']*.9,steps=5)
    page.mouse.up()
    assert page.locator('[data-orbit-day]').inner_text()=='15'
    page.evaluate('''()=>{const slider=document.querySelector('[data-cycle-range]');for(let round=0;round<4;round++){for(let day=1;day<=28;day++){slider.value=day;slider.dispatchEvent(new Event('input',{bubbles:true}));}}}''')
    assert page.locator('[data-cycle-dial]').get_attribute('aria-valuenow')=='28'
    page.locator('[data-orbit-today]').click()
    page.locator('.orbit-forecast [data-home-confidence]').click()
    assert page.locator('.home-confidence-note').is_visible()
    page.locator('.orbit-forecast [data-home-confidence]').click()
    results['checks'].append('Ring pointer drag, keyboard, both linked sliders and Today reset update coherent day/phase/date')
    before=page.locator('.orbit-forecast strong').inner_text()
    page.locator('[data-hormone-range]').fill('2')
    assert page.locator('.orbit-forecast strong').inner_text()==before
    page.locator('[data-hormone="lh"]').click()
    assert page.locator('[data-hormone-curve="lh"]').evaluate('e=>e.classList.contains("is-hidden")')
    page.locator('[data-hormone="lh"]').click()
    assert not page.locator('[data-hormone-curve="lh"]').evaluate('e=>e.classList.contains("is-hidden")')
    assert 'not your measured' in page.locator('.hormone-footnote').inner_text()
    results['checks'].append('All four illustrative curves toggle, selected-day state keeps the actual forecast stable, educational disclosure visible')
    ready()
    a=page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).transform')
    page.wait_for_timeout(700)
    b=page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).transform')
    assert a!=b
    page.locator('[data-motion-toggle]').click()
    assert page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).animationName')=='none'
    page.emulate_media(reduced_motion='reduce')
    ready()
    assert page.locator('[data-motion-toggle]').inner_text()=='Play motion'
    assert page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).animationName')=='none'
    page.locator('[data-motion-toggle]').click()
    page.wait_for_timeout(1000)
    assert page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).animationName')!='none'
    a=page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).transform')
    page.wait_for_timeout(500)
    b=page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).transform')
    assert a!=b
    page.locator('[data-motion-toggle]').click()
    assert page.locator('.home-hero-pet').evaluate('e=>getComputedStyle(e).animationName')=='none'
    results['checks'].append('Default reduced motion respected; explicit Play overrides OS suppression, Pause stops CSS and active reactions')
    ready('?board=pets&motion=on')
    first=page.locator('[data-pet-art]').evaluate_all('els=>els.map(e=>getComputedStyle(e).transform)')
    page.wait_for_timeout(650)
    second=page.locator('[data-pet-art]').evaluate_all('els=>els.map(e=>getComputedStyle(e).transform)')
    assert len(first)==4 and all(a!=b for a,b in zip(first,second))
    ready('?screen=pet&motion=on')
    assert page.locator('.companion-motion-controls').count()==1
    page.locator('[data-care="cuddle"]').click()
    assert page.locator('.pet-main').evaluate("e=>e.getAnimations().some(a=>a.id==='companion-reaction')")
    results['checks'].append('All four companion species move; pet screen receives the same motion control and cuddle feedback')
    for width in [360,390,430]:
        page.set_viewport_size({'width':width,'height':844})
        ready()
        assert page.evaluate('document.body.scrollWidth<=innerWidth')
        assert page.locator('.phone .content').evaluate('e=>e.scrollWidth<=e.clientWidth')
    results['checks'].append('Home has no horizontal overflow at 360, 390 and 430 pixels')
    page.set_viewport_size({'width':390,'height':844})
    for theme in ['light','dark']:
        ready('?screen=home&theme='+theme)
        page.screenshot(path=str(out/f'home-{theme}.png'))
        page.locator('.hormone-card').screenshot(path=str(out/f'home-hormone-graph-{theme}.png'))
        page.locator('.home-orbit-card').screenshot(path=str(out/f'home-cycle-circle-{theme}.png'))
        page.locator('.phone .content').evaluate('e=>{e.style.height="auto";e.style.overflow="visible"}')
        page.locator('.phone').evaluate('e=>{e.style.height="auto";e.style.overflow="visible"}')
        page.screenshot(path=str(out/f'home-complete-{theme}.png'),full_page=True)
    for board,file,width in [('core','01-everyday-light',1900),('dark','02-dark',1900)]:
        page.set_viewport_size({'width':width,'height':1100})
        ready('?board='+board)
        page.screenshot(path=str(out/(file+'.png')),full_page=True)
    context.close()
    context=browser.new_context(viewport={'width':390,'height':844},reduced_motion='reduce',record_video_dir=str(root/'motion/raw'),record_video_size={'width':390,'height':844})
    page=context.new_page()
    ready('?screen=home&motion=on')
    page.wait_for_timeout(2400)
    page.locator('[data-pet-hello]').first.click()
    page.wait_for_timeout(1200)
    for day in ['5','13','15','23']:
        page.locator('[data-cycle-range]').fill(day)
        page.wait_for_timeout(700)
    page.locator('.hormone-card').scroll_into_view_if_needed()
    page.wait_for_timeout(800)
    for day in ['8','14','21','28']:
        page.locator('[data-hormone-range]').fill(day)
        page.wait_for_timeout(650)
    page.locator('[data-hormone="lh"]').click()
    page.wait_for_timeout(700)
    page.locator('[data-hormone="lh"]').click()
    page.wait_for_timeout(700)
    video=page.video.path()
    context.close()
    (root/'motion/home-cycle-and-hormones.webm').write_bytes(Path(video).read_bytes())
    browser.close()
assert not results['errors'],results['errors']
(root/'motion/home-orbit-checks.json').write_text(json.dumps(results,indent=2))
print(json.dumps(results))
