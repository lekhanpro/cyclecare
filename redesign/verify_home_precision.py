from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
out=root/'screenshots'
results={'passed':[],'errors':[]}
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='reduce')
    page=context.new_page()
    page.on('pageerror',lambda e:results['errors'].append(str(e)))
    def ready(query='?screen=home'):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='domcontentloaded')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
        page.evaluate('document.fonts.ready')
        page.locator('img').evaluate_all('els=>Promise.all(els.map(e=>e.decode().catch(()=>null)))')
    ready()
    assert page.locator('.cycle-wheel img').count()==0
    assert page.locator('.precision-companion [data-pet-art]').count()==1
    assert page.locator('.home-phase-tab').count()==4
    assert page.locator('.home-window-row').count()==7
    page.screenshot(path=str(out/'home-precision-first.png'))
    page.locator('.hormone-card').screenshot(path=str(out/'home-precision-graph-first.png'))
    forecast=page.locator('.orbit-forecast strong').inner_text()
    page.locator('[data-cycle-range]').fill('15')
    assert page.locator('[data-hormone-day]').inner_text()=='Day 15 · Ovulation'
    assert page.locator('[data-orbit-metric]').inner_text().startswith('15')
    page.locator('[data-chart-today]').click()
    assert page.locator('[data-orbit-metric]').inner_text().startswith('6')
    plot=page.locator('[data-hormone-plot]')
    plot.scroll_into_view_if_needed()
    box=plot.bounding_box()
    page.mouse.move(box['x']+box['width']*(35+13/27*280)/336,box['y']+box['height']*.5)
    assert plot.get_attribute('aria-valuenow')=='14'
    assert 'Day 14' in page.locator('[data-chart-tooltip]').inner_text()
    assert page.locator('[data-cycle-range]').input_value()=='14'
    page.mouse.down()
    page.mouse.move(box['x']+box['width']*(35+20/27*280)/336,box['y']+box['height']*.5,steps=7)
    page.mouse.up()
    assert plot.get_attribute('aria-valuenow')=='21'
    assert page.locator('.orbit-forecast strong').inner_text()==forecast
    results['passed'].append('Pet removed from ring; hover, pointer drag and linked ring/chart selection keep the forecast stable')
    plot.focus()
    page.keyboard.press('ArrowLeft')
    assert plot.get_attribute('aria-valuenow')=='20'
    page.keyboard.press('Home')
    assert plot.get_attribute('aria-valuenow')=='1'
    page.keyboard.press('End')
    assert plot.get_attribute('aria-valuenow')=='28'
    page.locator('[data-hormone="estrogen"]').click()
    assert page.locator('.hormone-area').count()==1
    assert page.locator('.hormone-curve.is-muted').count()==3
    assert page.locator('[data-hormone="estrogen"]').get_attribute('aria-pressed')=='true'
    page.locator('[data-hormone="all"]').click()
    assert page.locator('.hormone-curve.is-muted').count()==0
    for hormone in ['estrogen','progesterone','lh','fsh']:
        assert 'C' in page.locator(f'[data-hormone-curve="{hormone}"]').get_attribute('d')
    results['passed'].append('Keyboard scrubbing, four distinct smooth cubic curves, hormone focus and All reset work')
    page.locator('[data-cycle-range]').fill('23')
    page.locator('[data-chart-zoom="phase"]').click()
    assert page.locator('[data-chart-zoom="phase"]').get_attribute('aria-pressed')=='true'
    assert page.locator('.precision-date').count()==3
    assert page.locator('.precision-date').first.text_content()=='Oct 22'
    page.locator('[data-chart-zoom="cycle"]').click()
    assert page.locator('.precision-date').count()==5
    before=plot.bounding_box()['height']
    page.locator('[data-chart-expand]').click()
    assert plot.bounding_box()['height']>before+50
    page.locator('[data-chart-expand]').click()
    results['passed'].append('Phase zoom changes the time domain and dates; expansion increases plotting room')
    for day in [1,8,14,15,23,28]:
        page.locator('[data-hormone-range]').fill(str(day))
        assert page.locator('[data-cycle-dial]').get_attribute('aria-valuenow')==str(day)
        assert page.locator('.hormone-reading').count()==4
    for width in [360,390,430]:
        page.set_viewport_size({'width':width,'height':844})
        ready()
        assert page.locator('.phone .content').evaluate('e=>e.scrollWidth<=e.clientWidth')
    results['passed'].append('Day-by-day readouts refresh; no horizontal overflow at 360/390/430 px')
    page.set_viewport_size({'width':390,'height':844})
    for theme in ['light','dark']:
        ready('?screen=home&theme='+theme)
        page.screenshot(path=str(out/f'home-{theme}.png'))
        page.locator('.phone .content').evaluate('e=>{e.style.height="auto";e.style.overflow="visible"}')
        page.locator('.phone').evaluate('e=>{e.style.height="auto";e.style.overflow="visible"}')
        page.locator('.home-orbit-card').screenshot(path=str(out/f'home-cycle-circle-{theme}.png'))
        page.locator('.hormone-card').screenshot(path=str(out/f'home-hormone-graph-{theme}.png'))
        page.screenshot(path=str(out/f'home-complete-{theme}.png'),full_page=True)
    for board,file,width in [('core','01-everyday-light',1900),('dark','02-dark',1900)]:
        page.set_viewport_size({'width':width,'height':1100})
        ready('?board='+board)
        page.screenshot(path=str(out/(file+'.png')),full_page=True)
    context.close()
    context=browser.new_context(viewport={'width':390,'height':844},has_touch=True,is_mobile=True,reduced_motion='reduce',record_video_dir=str(root/'motion/raw'),record_video_size={'width':390,'height':844})
    page=context.new_page()
    ready('?screen=home&motion=on')
    page.wait_for_timeout(1000)
    page.locator('[data-cycle-range]').fill('9')
    page.wait_for_timeout(700)
    page.locator('[data-orbit-today]').click()
    page.wait_for_timeout(700)
    page.locator('[data-hormone-plot]').scroll_into_view_if_needed()
    box=page.locator('[data-hormone-plot]').bounding_box()
    cdp=context.new_cdp_session(page)
    cdp.send('Input.dispatchTouchEvent',{'type':'touchStart','touchPoints':[{'x':box['x']+box['width']*.45,'y':box['y']+box['height']*.5}]})
    page.wait_for_timeout(100)
    cdp.send('Input.dispatchTouchEvent',{'type':'touchMove','touchPoints':[{'x':box['x']+box['width']*.65,'y':box['y']+box['height']*.5}]})
    cdp.send('Input.dispatchTouchEvent',{'type':'touchEnd','touchPoints':[]})
    assert page.locator('[data-hormone-plot]').get_attribute('aria-valuenow')=='19'
    results['passed'].append('Browser touch events scrub the chart on a mobile viewport')
    for day in ['5','13','15','23']:
        page.locator('[data-hormone-range]').fill(day)
        page.wait_for_timeout(550)
    page.locator('[data-hormone="progesterone"]').click()
    page.wait_for_timeout(900)
    page.locator('[data-chart-zoom="phase"]').click()
    page.wait_for_timeout(900)
    page.locator('[data-chart-expand]').click()
    page.wait_for_timeout(900)
    video=page.video.path()
    context.close()
    (root/'motion/home-precision-interactions.webm').write_bytes(Path(video).read_bytes())
    browser.close()
assert not results['errors'],results['errors']
(root/'motion/home-precision-checks.json').write_text(json.dumps(results,indent=2))
print(json.dumps(results))
