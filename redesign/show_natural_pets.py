from pathlib import Path
from playwright.sync_api import sync_playwright
import subprocess,json
import imageio_ffmpeg
root=Path(__file__).parent
report=[]
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--enable-unsafe-swiftshader'])
    context=browser.new_context(viewport={'width':390,'height':844},record_video_dir=str(root/'motion/raw'),record_video_size={'width':390,'height':844})
    page=context.new_page()
    page.goto('http://127.0.0.1:4178/?screen=pet&motion=on&revision=natural-8')
    page.wait_for_function("document.querySelector('[data-natural-pet=ready]')")
    page.wait_for_timeout(500)
    for action in ['water','checkin','breathe']:
        page.locator(f'[data-support-action="{action}"]').click()
        page.wait_for_function("document.querySelector('.support-stage').dataset.film==='on'")
        page.wait_for_timeout(2400)
        assert page.locator('.natural-pet-film').evaluate('e=>!e.paused&&e.currentTime>1')
        report.append(action+' visible button starts actual MP4 and reveals habitat')
    canvas=page.locator('.natural-pet-canvas');canvas.scroll_into_view_if_needed();box=canvas.bounding_box()
    def point(x,y):return box['x']+x/320*box['width'],box['y']+y/340*box['height']
    a,b=point(155,175);page.mouse.move(a,b);page.mouse.down();page.mouse.move(a+30,b,steps=18);page.mouse.up();page.wait_for_timeout(1700)
    a,b=point(200,65);page.mouse.click(a,b);page.wait_for_timeout(1700)
    a,b=point(132,290);page.mouse.click(a,b);page.wait_for_timeout(1700)
    a,b=point(155,175);page.mouse.move(a,b);page.mouse.down();page.wait_for_timeout(700)
    assert page.locator('.support-stage').get_attribute('data-touch-response')=='hold'
    page.mouse.up();page.wait_for_timeout(1600)
    page.screenshot(path=str(root/'screenshots/pet-support/natural-demo.png'))
    source=page.video.path();context.close();browser.close()
target=root/'motion/natural-pet-demo.mp4'
subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(),'-y','-loglevel','error','-i',str(source),'-an','-c:v','libx264','-preset','fast','-crf','20','-pix_fmt','yuv420p','-movflags','+faststart',str(target)],check=True)
(root/'motion/natural-demo-checks.json').write_text(json.dumps(report+['Head hold tested; concise MP4 demo exported'],indent=2))
print(target,flush=True)
