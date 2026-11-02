from pathlib import Path
from playwright.sync_api import sync_playwright
import json

ROOT=Path(__file__).parent
checks=[]
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    page=browser.new_page(viewport={'width':390,'height':844})
    def open_screen(name):
        page.goto('http://127.0.0.1:4178/?screen='+name)
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
    open_screen('home')
    page.locator('.nav [data-go="calendar"]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='calendar'
    page.locator('[data-month="1"]').click()
    assert 'November' in page.locator('.month-title').inner_text()
    page.locator('.day:not(.outside)').nth(10).click()
    assert 'november' in page.locator('.selected-date').inner_text().lower()
    checks.append('Main navigation, month navigation and selected-day feedback pass')
    page.locator('.nav [data-go="log"]').click()
    page.get_by_role('button',name='Happy',exact=True).click()
    assert page.get_by_role('button',name='Happy',exact=True).get_attribute('aria-pressed')=='true'
    page.locator('[data-show-symptoms]').click()
    assert page.locator('#more-symptoms').is_visible()
    page.get_by_role('button',name='Acne',exact=True).click()
    page.locator('[data-save]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='success'
    checks.append('Mood and additional symptom selection, saved confirmation pass')
    open_screen('companions')
    page.locator('[data-pet="3"]').click()
    page.get_by_role('button',name='Say hello to Pip').click()
    assert 'Pip' in page.locator('h1').inner_text()
    page.locator('[data-care="feed"]').click()
    assert page.locator('[data-care="feed"]').is_disabled()
    checks.append('Companion selection and treat feedback pass')
    open_screen('settings')
    page.get_by_role('switch',name='Dark appearance').click()
    assert 'dark' in page.locator('.phone').get_attribute('class')
    color=page.locator('h1').evaluate('el=>getComputedStyle(el).color')
    assert color=='rgb(243, 233, 236)',color
    checks.append('Dark appearance toggle and heading foreground inheritance pass')
    page.set_viewport_size({'width':360,'height':800})
    open_screen('log')
    assert page.evaluate('document.body.scrollWidth<=innerWidth')
    checks.append('360px viewport has no horizontal document overflow')
    browser.close()
(ROOT/'screenshots/interaction-checks.json').write_text(json.dumps({'passed':checks,'sample_data_only':True},indent=2))
print(json.dumps(checks,indent=2))
