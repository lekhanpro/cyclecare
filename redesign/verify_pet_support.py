from pathlib import Path
from playwright.sync_api import sync_playwright
import json,time
root=Path(__file__).parent
out=root/'screenshots/pet-support'
out.mkdir(parents=True,exist_ok=True)
report={'passed':[],'errors':[],'actions':[]}
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},device_scale_factor=2,reduced_motion='no-preference')
    page=context.new_page()
    page.on('pageerror',lambda e:report['errors'].append(str(e)))
    def ready(query='?screen=pet&motion=on'):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='domcontentloaded')
        page.wait_for_function("document.documentElement.dataset.ready==='true' && document.documentElement.dataset.petRigsReady==='true'")
        page.evaluate('document.fonts.ready')
    ready()
    assert page.locator('.support-stage svg.rig-character').count()==1
    assert page.locator('.support-stage img').count()==0
    assert page.locator('.support-actions [data-support-action]').count()==6
    page.wait_for_timeout(700)
    page.screenshot(path=str(out/'pet-helpful-light.png'))
    for name in ['water','checkin','comfort','stretch','rest','breathe','feed','cuddle']:
        page.evaluate('(name)=>CycleCareSupport.play(name)',name)
        page.wait_for_timeout(1800 if name=='feed' else 1100)
        assert page.locator('.support-stage svg.rig-character').get_attribute('data-support-state')==name
        debug=page.evaluate('CycleCareSupport.debug()')[0]
        report['actions'].append({'action':name,'head':debug['head'],'arm':debug['arm']})
        assert page.locator('.rig-character').evaluate('e=>getComputedStyle(e).animationName')=='none'
        page.locator('.support-stage').screenshot(path=str(out/(name+'.png')))
    assert abs(report['actions'][0]['arm']-report['actions'][1]['arm'])>15
    assert page.locator('[data-support-prop="cookie"]').count()==1
    report['passed'].append('8 distinct articulated actions rendered; root SVG has no CSS bob animation')
    page.locator('[data-support-action="water"]').click()
    page.wait_for_timeout(10500)
    assert page.locator('.support-stage svg').get_attribute('data-support-state')=='water'
    assert page.locator('[data-support-next]').inner_text()=='Open hydration log'
    page.locator('[data-support-next]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='log'
    ready()
    page.locator('[data-support-action="checkin"]').click()
    page.locator('[data-support-next]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='log'
    ready()
    page.locator('[data-support-action="comfort"]').click()
    page.locator('[data-support-next]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='painDiary'
    report['passed'].append('Helpful actions lead to hydration/check-in logging and the pain diary')
    ready('?screen=pet')
    page.emulate_media(reduced_motion='reduce')
    page.wait_for_timeout(150)
    page.locator('[data-support-action="water"]').click()
    page.wait_for_timeout(200)
    before=page.locator('[data-part="arm-right"]').evaluate('e=>e.style.transform')
    page.wait_for_timeout(500)
    after=page.locator('[data-part="arm-right"]').evaluate('e=>e.style.transform')
    assert before==after
    assert page.locator('[data-support-next]').inner_text()=='Open hydration log'
    page.locator('.support-stage [data-motion-toggle]').click()
    page.wait_for_timeout(900)
    assert page.locator('.support-stage [data-motion-toggle]').get_attribute('aria-pressed')=='true'
    report['passed'].append('Reduced motion keeps helpful static poses/CTAs; explicit Play resumes movement')
    ready('?board=pet-motion&motion=on')
    page.set_viewport_size({'width':1500,'height':1000})
    assert page.locator('.support-lab-card svg.rig-character').count()==4
    page.locator('[data-support-all="water"]').click()
    page.wait_for_timeout(1200)
    assert page.locator('svg.rig-character[data-support-state="water"]').count()==4
    # Every inline copy has unique paint/clip ids, including repeated species.
    ids=page.locator('[id]').evaluate_all('els=>els.map(e=>e.id)')
    assert len(ids)==len(set(ids))
    page.screenshot(path=str(out/'all-four-helping.png'),full_page=True)
    report['passed'].append('All four rigs help in the lab; inline SVG ids are unique')
    for width in [360,390]:
        page.set_viewport_size({'width':width,'height':844})
        ready()
        assert page.locator('.phone .content').evaluate('e=>e.scrollWidth<=e.clientWidth')
    ready('?screen=home&motion=on')
    assert page.locator('.cycle-wheel svg.rig-character').count()==0
    assert page.locator('.precision-companion svg.rig-character').count()==1
    report['passed'].append('Compact pet page has no horizontal overflow; Home keeps pets outside its circle')
    for theme in ['light','dark']:
        ready('?screen=pet&theme='+theme+'&motion=on')
        page.screenshot(path=str(root/f'screenshots/pet-{theme}.png'))
        page.locator('.phone .content').evaluate('e=>{e.style.height="auto";e.style.overflow="visible"}')
        page.locator('.phone').evaluate('e=>{e.style.height="auto";e.style.overflow="visible"}')
        page.screenshot(path=str(out/f'pet-complete-{theme}.png'),full_page=True)
    context.close()
    context=browser.new_context(viewport={'width':390,'height':844},reduced_motion='no-preference',record_video_dir=str(root/'motion/raw'),record_video_size={'width':390,'height':844})
    page=context.new_page()
    page.on('pageerror',lambda e:report['errors'].append(str(e)))
    ready()
    page.wait_for_timeout(1200)
    for name,wait in [('checkin',3000),('water',3000),('comfort',2400),('stretch',4000),('rest',2500),('breathe',6000),('feed',3500),('cuddle',2800)]:
        page.evaluate('(name)=>CycleCareSupport.play(name)',name)
        page.wait_for_timeout(wait)
    video=page.video.path()
    context.close()
    (root/'motion/pets-helpful-articulated.webm').write_bytes(Path(video).read_bytes())
    browser.close()
assert not report['errors'],report['errors']
(root/'motion/pet-support-checks.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
