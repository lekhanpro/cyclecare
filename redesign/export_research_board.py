from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    page=browser.new_page(viewport={'width':1550,'height':1100},reduced_motion='reduce')
    page.goto('http://127.0.0.1:4178/?board=research',wait_until='networkidle')
    page.wait_for_function("document.documentElement.dataset.ready==='true'")
    # A curated contact sheet supplements the complete indexed archive.
    wanted=['01-','07-','08-','10-','14-','20-','22-','26-','30-','41-','45-','48-','51-','65-','68-']
    page.locator('.research-videos').evaluate('el=>el.remove()')
    page.locator('.research-captures a').evaluate_all('(els,wanted)=>els.forEach(el=>{const file=el.getAttribute("href").split("/").pop();if(!wanted.some(p=>file.startsWith(p)))el.remove();else el.querySelector("img").removeAttribute("loading")})',wanted)
    page.locator('.research-captures img').evaluate_all('imgs=>Promise.all(imgs.map(i=>i.decode()))')
    page.screenshot(path=str(root/'screenshots/12-emulator-research.jpg'),full_page=True,quality=90)
    assert page.locator('.research-captures img').count()>=12
    browser.close()
print('Curated actual-emulator contact sheet saved. Full capture archive remains in the research gallery.')
