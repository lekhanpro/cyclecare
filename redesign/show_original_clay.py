from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
errors=[]
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},record_video_dir=str(root/'motion/raw'),record_video_size={'width':390,'height':844},reduced_motion='no-preference')
    page=context.new_page();page.on('pageerror',lambda e:errors.append(str(e)))
    page.goto('http://127.0.0.1:4178/?screen=pet&motion=on&activity=checkin&revision=original-clay-7',wait_until='networkidle')
    page.wait_for_function("document.documentElement.dataset.petRigsReady==='true'")
    page.wait_for_timeout(1200)
    assert page.locator('.rig-character').get_attribute('data-support-state')=='checkin'
    assert 'luna-bunny.png' in page.locator('[data-part="original-rest"] image').get_attribute('href')
    page.locator('.support-stage').screenshot(path=str(root/'screenshots/pet-support/original-clay-checkin.png'))
    page.wait_for_timeout(1700)
    for name,duration in [('water',2600),('breathe',5600),('comfort',2400)]:
        page.locator('[data-support-action="'+name+'"]').click()
        page.locator('.support-stage').scroll_into_view_if_needed()
        page.wait_for_timeout(duration)
        assert page.locator('.rig-character').get_attribute('data-support-state')==name
    page.locator('[data-support-stop]').click()
    page.locator('.support-stage').scroll_into_view_if_needed()
    page.wait_for_timeout(1000)
    assert page.locator('[data-part="original-rest"]').is_visible()
    assert page.locator('[data-part="root"]').evaluate('e=>getComputedStyle(e).visibility')=='hidden'
    page.locator('.support-stage').screenshot(path=str(root/'screenshots/pet-support/original-clay-rest.png'))
    video=page.video.path();context.close()
    (root/'motion/original-clay-demo.webm').write_bytes(Path(video).read_bytes())
    browser.close()
assert not errors,errors
(root/'motion/original-clay-checks.json').write_text(json.dumps({'auto_checkin_scene':True,'helpful_controls':'water/breathe/comfort','rest_pose':'untouched original PNG visible; articulated layers hidden','errors':errors},indent=2))
print('Original-clay demo recorded; check-in, water, breathing, comfort and exact resting picture verified.')
