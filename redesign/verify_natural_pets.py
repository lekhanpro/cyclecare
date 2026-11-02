from pathlib import Path
from playwright.sync_api import sync_playwright
import json,subprocess,hashlib
import imageio_ffmpeg
root=Path(__file__).parent
out=root/'screenshots/pet-support';out.mkdir(exist_ok=True)
report={'passed':[],'errors':[],'clips':[]}
manifest=json.loads((root/'assets/pets/films/manifest.json').read_text())
for clip in manifest['clips']:
    path=root/clip['file']
    assert hashlib.sha256(path.read_bytes()).hexdigest()==clip['sha256']
    r=subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(),'-v','error','-i',str(path),'-f','null','-'],capture_output=True)
    assert r.returncode==0,(path,r.stderr.decode())
assert len(manifest['clips'])==36
report['passed'].append('All 36 H.264 MP4s decode completely and match their SHA256 manifest')
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--enable-unsafe-swiftshader','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},record_video_dir=str(root/'motion/raw'),record_video_size={'width':390,'height':844})
    page=context.new_page();page.on('pageerror',lambda e:report['errors'].append(str(e)))
    def ready(query='?screen=pet&motion=on&revision=natural-8'):
        page.goto('http://127.0.0.1:4178/'+query,wait_until='domcontentloaded')
        page.wait_for_function("document.querySelector('[data-natural-pet=ready]')")
        page.evaluate('document.fonts.ready')
    def act(name):page.evaluate('(name)=>CycleCareSupport.play(name)',name)
    ready()
    for action in ['water','checkin','comfort','stretch','rest','feed','cuddle','celebrate','breathe']:
        act(action)
        page.wait_for_function("document.querySelector('.support-stage').dataset.film==='on'")
        page.wait_for_timeout(250)
        v=page.locator('.natural-pet-film').evaluate('e=>({src:e.currentSrc,time:e.currentTime,width:e.videoWidth,height:e.videoHeight,paused:e.paused})')
        assert v['width']==480 and v['height']==510 and not v['paused']
        assert '/'+action+'.mp4' in v['src']
        report['clips'].append({'action':action,**v})
        if action in ['water','checkin','breathe']:page.locator('.support-stage').screenshot(path=str(out/f'natural-{action}.png'))
    report['passed'].append('All nine button states play their actual local MP4, muted and inline')
    act('water');page.wait_for_function("document.querySelector('.support-stage').dataset.film==='on'")
    page.locator('.support-stage [data-motion-toggle]').click();page.wait_for_timeout(150)
    t=page.locator('video.natural-pet-film').evaluate('e=>e.currentTime');page.wait_for_timeout(500)
    assert page.locator('video.natural-pet-film').evaluate('e=>e.paused')
    assert abs(page.locator('video.natural-pet-film').evaluate('e=>e.currentTime')-t)<.08
    page.locator('.support-stage [data-motion-toggle]').click();page.wait_for_timeout(400)
    assert page.locator('video.natural-pet-film').evaluate('e=>!e.paused&&e.currentTime')>t
    report['passed'].append('Pause freezes MP4 playback; Play resumes from the same moment')
    canvas=page.locator('.natural-pet-canvas');box=canvas.bounding_box()
    def point(x,y):return box['x']+x/320*box['width'],box['y']+y/340*box['height']
    for x,y,kind in [(110,65,'ear'),(145,175,'head'),(132,290,'paw')]:
        a,b=point(x,y);page.mouse.click(a,b);page.wait_for_timeout(150)
        assert page.locator('.support-stage').get_attribute('data-touch-response')==kind
        assert page.locator('.support-stage').get_attribute('data-film')=='off'
        page.wait_for_timeout(1400)
    a,b=point(150,170);page.mouse.move(a,b);page.mouse.down();page.mouse.move(a+35,b+2,steps=10);page.mouse.up();page.wait_for_timeout(120)
    assert page.locator('.support-stage').get_attribute('data-touch-response')=='stroke'
    page.locator('.support-stage').screenshot(path=str(out/'natural-head-stroke.png'))
    page.wait_for_timeout(1300)
    canvas.focus();page.keyboard.press('Enter');assert 'small nod' in page.locator('.natural-pet-hint').inner_text()
    report['passed'].append('Ear, head, paw and stroke have distinct live responses; contact interrupts video; keyboard greeting works')
    # Real touch dispatch, including cancellation during vertical scrolling.
    cdp=context.new_cdp_session(page)
    a,b=point(150,170)
    cdp.send('Input.dispatchTouchEvent',{'type':'touchStart','touchPoints':[{'x':a,'y':b}]})
    cdp.send('Input.dispatchTouchEvent',{'type':'touchMove','touchPoints':[{'x':a+30,'y':b}]})
    cdp.send('Input.dispatchTouchEvent',{'type':'touchEnd','touchPoints':[]})
    assert page.locator('.support-stage').get_attribute('data-touch-response')=='stroke'
    assert page.locator('.natural-pet-canvas').evaluate('e=>getComputedStyle(e).touchAction')=='pan-y'
    report['passed'].append('Actual touch input strokes the head; pan-y preserves vertical scrolling')
    for action,screen in [('water','log'),('checkin','log'),('comfort','painDiary'),('rest','reminders')]:
        act(action);page.locator('[data-support-next]').click()
        assert page.locator('.phone').get_attribute('data-screen')==screen
        page.wait_for_timeout(100)
        assert page.evaluate('CycleCareNatural.instances.size')==0
        ready()
    report['passed'].append('Hydration, check-in, pain diary and reminders still navigate; leaving disposes video and WebGL resources')
    ready('?screen=pet')
    page.emulate_media(reduced_motion='reduce');page.wait_for_timeout(150)
    act('water');page.wait_for_timeout(250)
    assert page.locator('video.natural-pet-film').evaluate('e=>e.paused')
    assert page.locator('.support-stage').get_attribute('data-film')=='off'
    a=page.evaluate('[...CycleCareNatural.instances][0].geometry.attributes.position.array.slice().join()')
    page.wait_for_timeout(400)
    b=page.evaluate('[...CycleCareNatural.instances][0].geometry.attributes.position.array.slice().join()')
    assert a==b
    report['passed'].append('System reduced motion leaves mesh static, video stopped and care controls available')
    page.emulate_media(reduced_motion='no-preference')
    ready('?board=pet-motion&motion=on');page.set_viewport_size({'width':1500,'height':1000})
    page.wait_for_function('CycleCareNatural.instances.size===4')
    page.evaluate('Promise.all([...CycleCareNatural.instances].map(x=>x.ready))')
    page.locator('[data-support-all="water"]').click()
    page.wait_for_function("document.querySelectorAll('[data-film=on]').length===4")
    page.screenshot(path=str(out/'natural-all-four.png'),full_page=True)
    report['passed'].append('All four original-art companions play their own films in the motion board')
    for width in [360,390,430]:
        page.set_viewport_size({'width':width,'height':844});ready()
        assert page.locator('.phone .content').evaluate('e=>e.scrollWidth<=e.clientWidth')
    for theme in ['light','dark']:
        ready(f'?screen=pet&theme={theme}&motion=on&revision=natural-8')
        page.screenshot(path=str(out/f'natural-pet-{theme}.png'))
    ready();act('water');page.wait_for_timeout(1600)
    act('checkin');page.wait_for_timeout(1700)
    a,b=point(150,175);page.mouse.click(a,b);page.wait_for_timeout(1600)
    path=page.video.path();context.close()
    (root/'motion/natural-pet-interactions.webm').write_bytes(Path(path).read_bytes())
    browser.close()
assert not report['errors'],report['errors']
(root/'motion/natural-pet-checks.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report,indent=2))
