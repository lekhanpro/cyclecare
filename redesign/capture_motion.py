from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
out=root/'motion'
out.mkdir(exist_ok=True)
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    context=browser.new_context(viewport={'width':390,'height':844},record_video_dir=str(out/'raw'),record_video_size={'width':390,'height':844},reduced_motion='no-preference')
    page=context.new_page()
    page.goto('http://127.0.0.1:4178/?screen=home',wait_until='networkidle')
    page.wait_for_function("document.documentElement.dataset.ready==='true'")
    page.wait_for_timeout(1000)
    phase=page.locator('[data-home-phase]').first
    if phase.count():
        phase.click();page.wait_for_timeout(800)
    page.locator('.phone .content').evaluate('el=>el.scrollTo({top:560,behavior:"smooth"})')
    page.wait_for_timeout(1500)
    page.locator('.nav [data-go="log"]').click();page.wait_for_timeout(900)
    page.locator('[data-log-disclose="symptoms"]').click()
    page.locator('[data-log-group="symptoms"]').scroll_into_view_if_needed()
    page.wait_for_timeout(1200)
    page.locator('[data-log-option="symptomsBody"]').first.click();page.wait_for_timeout(800)
    page.locator('[data-save]').click();page.wait_for_timeout(1300)
    page.locator('[data-go="pet"]').last.click();page.wait_for_timeout(1400)
    page.locator('[data-care="cuddle"]').click();page.wait_for_timeout(1200)
    path=page.video.path()
    context.close();browser.close()
    (out/'redesign-walkthrough.webm').write_bytes(Path(path).read_bytes())
print('Motion-enabled walkthrough saved.')
