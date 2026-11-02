from pathlib import Path
from playwright.sync_api import sync_playwright
import json
root=Path(__file__).parent
checks=[]
errors=[]
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
    page=browser.new_page(viewport={'width':390,'height':844},reduced_motion='reduce')
    page.on('pageerror',lambda e:errors.append(str(e)))
    def open_screen(s):
        page.goto('http://127.0.0.1:4178/?screen='+s,wait_until='networkidle')
        page.wait_for_function("document.documentElement.dataset.ready==='true'")
    open_screen('home')
    assert page.locator('[data-home-phase]').count()>=4
    assert page.get_by_text('Fertile window',exact=True).count()>=1
    assert page.get_by_text('PMS window',exact=True).count()>=1
    page.locator('[data-home-confidence]').click()
    assert page.locator('.home-confidence-note').is_visible()
    checks.append('Home includes all phases, fertile/PMS windows and working confidence disclosure')
    open_screen('calendar')
    page.locator('[data-calendar-mode="year"]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='calendarYear'
    checks.append('Year overview is a designed screen, not a placeholder toast')
    open_screen('log')
    assert page.locator('[data-log-disclose]').count()==12
    page.locator('[data-log-disclose="symptoms"]').click()
    page.locator('[data-log-group="symptoms"]').scroll_into_view_if_needed()
    option=page.locator('[data-log-option="symptomsBody"]').first
    previous=option.get_attribute('aria-pressed')
    option.click()
    assert option.get_attribute('aria-pressed')!=previous
    page.locator('[data-log-disclose="rest"]').click()
    water=page.locator('[data-log-input="waterMl"]')
    if water.count():
        water.fill('0')
        page.locator('[data-log-disclose="rest"]').click()
        page.locator('[data-log-disclose="rest"]').click()
        assert page.locator('[data-log-input="waterMl"]').input_value()=='0'
    page.locator('[data-save]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='success'
    checks.append('12 logging disclosures, option feedback, optional numeric values and save confirmation work')
    open_screen('reminders')
    page.locator('[data-nudge]').click()
    assert page.locator('.phone').get_attribute('data-screen')=='reminderEdit'
    checks.append('Reminder creation opens the full editor')
    page.goto('http://127.0.0.1:4178/?board=logging',wait_until='networkidle')
    page.wait_for_function("document.documentElement.dataset.ready==='true'")
    assert page.locator('.logging-specimen').count()==12
    page.set_viewport_size({'width':1550,'height':1100})
    page.screenshot(path=str(root/'screenshots/11-logging-library.png'),full_page=True)
    checks.append('Full 12-group logging library renders all choices')
    for width in [360,390]:
        page.set_viewport_size({'width':width,'height':844})
        for s in ['home','log','reminderEdit','calendarYear','appearance','condition']:
            open_screen(s)
            assert page.evaluate('document.body.scrollWidth<=innerWidth'),s
    checks.append('Representative complex screens have no horizontal document overflow at360/390px')
    browser.close()
assert not errors,errors
catalog=json.loads((root/'logging-catalog.json').read_text())
icons=json.loads((root/'assets/icon-data.json').read_text())
refs=[]
for g in catalog['groups']:
    refs.append(g['icon'])
    for f in g['fields']:
        refs.append(f['icon'])
        refs.extend(o['icon'] for o in f.get('options',[]))
assert all(i in icons for i in refs)
checks.append('Every catalogue group, field and option resolves to a delivered icon')
(root/'screenshots/interaction-checks.json').write_text(json.dumps({'passed':checks,'errors':errors,'sample_data_only':True},indent=2))
print(json.dumps(checks,indent=2))
