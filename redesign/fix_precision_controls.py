from pathlib import Path
root=Path(__file__).parent
p=root/'home-precision.js'
s=p.read_text(encoding='utf-8').replace('home.dataset.chartZoom','home.dataset.chartRange')
s=s.replace("home.dataset.hormoneFocus=focus.dataset.hormone;updateGraph(home,true);", "const key=focus.dataset.hormone,retainFocus=document.activeElement===focus;home.dataset.hormoneFocus=key;updateGraph(home,true);if(retainFocus)home.querySelector(`[data-hormone=\"${key}\"]`)?.focus({preventScroll:true});")
p.write_text(s,encoding='utf-8')
p=root/'verify_home_precision.py'
s=p.read_text()
start=s.index('    # Touch pointer dispatch')
end=s.index("    for day in ['5'",start)
s=s[:start]+'''    cdp=context.new_cdp_session(page)
    cdp.send('Input.dispatchTouchEvent',{'type':'touchStart','touchPoints':[{'x':box['x']+box['width']*.45,'y':box['y']+box['height']*.5}]})
    page.wait_for_timeout(100)
    cdp.send('Input.dispatchTouchEvent',{'type':'touchMove','touchPoints':[{'x':box['x']+box['width']*.65,'y':box['y']+box['height']*.5}]})
    cdp.send('Input.dispatchTouchEvent',{'type':'touchEnd','touchPoints':[]})
    assert page.locator('[data-hormone-plot]').get_attribute('aria-valuenow')=='19'
    results['passed'].append('Browser touch events scrub the chart on a mobile viewport')
'''+s[end:]
p.write_text(s)
print('Control state is separate from control selectors; keyboard focus retained.')
