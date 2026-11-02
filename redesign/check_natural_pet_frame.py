from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).parent
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--enable-unsafe-swiftshader'])
    page=browser.new_page(viewport={'width':390,'height':844})
    page.on('pageerror',lambda e:print('ERROR',e))
    page.goto('http://127.0.0.1:4178/?screen=pet&motion=on&revision=natural-8')
    page.wait_for_function("document.querySelector('[data-natural-pet=ready]')")
    page.wait_for_timeout(500)
    page.locator('.support-stage').screenshot(path=str(root/'screenshots/pet-support/natural-mesh.png'))
    print(page.evaluate('({instances:CycleCareNatural.instances.size,canvas:!!document.querySelector(".natural-pet-canvas")})'))
    browser.close()
