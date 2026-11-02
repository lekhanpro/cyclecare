from pathlib import Path
from urllib.request import urlopen
from PIL import Image
import json, re, zipfile

ROOT=Path(__file__).parent
p=ROOT/'design.js'
s=p.read_text(encoding='utf8')
s=s.replace('113 named SVG assets: all 92 existing icon semantics plus 21 interface controls.', '168 named SVG assets covering all 92 registered semantics and every existing app glyph, with additional symptom and interface artwork.')
s=s.replace("[['None','spotting'],['Light','flow'],['Medium','flow'],['Heavy','flow']]", "[['None','circle'],['Spotting','spotting'],['Light','flow'],['Medium','flow'],['Heavy','flow']]")
s=s.replace("choice('Tender breasts','pain')", "choice('Tender breasts','breast')")
s=s.replace("${choice('More +','plus')}", '<button class="choice" data-show-symptoms>'+"${icon('plus')}"+'<span>More +</span></button>')
s=s.replace('</div></section><section class="log-section"><h2>Pain level', '</div><div class="advanced" id="more-symptoms"><div class="symptom-grid">'+"${[['Acne','acne'],['Nausea','nausea'],['Back pain','backPain'],['Cravings','cookie'],['Dizziness','dizzy'],['Digestion','digestion'],['Sleep changes','moonOff'],['Hot flashes','hotFlash'],['Night sweats','nightSweat'],['Pelvic discomfort','pelvis'],['Insomnia','insomnia']].map(([t,i])=>choice(t,i)).join('')}"+'</div></div></section><section class="log-section"><h2>Pain level')
s=s.replace("if(b.hasAttribute('data-save'))", "if(b.hasAttribute('data-show-symptoms'))b.closest('.phone').querySelector('#more-symptoms').classList.toggle('open');if(b.hasAttribute('data-save'))")
s=s.replace("'Continue','companions','forward'", "'Continue','setup','forward'")
# An onboarding form design, without inventing cycle data for a new user.
setup='''
function setup(){return `${back('A little about your cycle','goals')}<div class="row between" style="margin-bottom:24px"><span class="overline muted">Your starting point</span><span class="onboard-progress"><i class="on"></i><i class="on"></i><i></i></span></div><h1 class="serif" style="font-size:34px;line-height:1.15;margin-bottom:12px">Let’s start<br>where you are.</h1><p class="companion-intro">When did your last period begin?<br>An approximate date is okay.</p><section class="card calendar-card"><div class="month-heading"><button type="button" aria-label="Previous month">${icon('back')}</button><h2>October <span class="muted">2026</span></h2><button type="button" aria-label="Next month">${icon('forward')}</button></div><div class="calendar-grid">${['M','T','W','T','F','S','S'].map(d=>`<div class="dow">${d}</div>`).join('')}${Array.from({length:35},(_,i)=>{const day=i-2;return `<button class="day ${day<1||day>31?'outside':''} ${day===8?'selected':''}" data-onboard-date>${day<1?30+day:day>31?day-31:day}</button>`;}).join('')}</div></section><section class="card" style="margin-top:16px"><div class="row between"><span><strong style="font-size:13px">Typical cycle length</strong><p class="muted" style="font-size:10px;margin-top:5px">You can leave this blank if you’re unsure.</p></span><label class="row" style="gap:5px"><input type="number" aria-label="Typical cycle length in days" placeholder="—" min="1" max="120" style="width:42px;background:var(--canvas);border:1px solid var(--line);border-radius:9px;padding:8px;color:var(--ink)"><span class="muted" style="font-size:11px">days</span></label></div></section><div style="margin-top:20px">${primary('Find my companion','companions','forward')}</div><button class="text-button full" data-go="companions" style="margin-top:6px">I’m not sure — I’ll add this later</button>`;}
SCREENS.setup=setup;
titles.setup=['21','Start where you are'];
'''
if 'SCREENS.setup=setup' not in s:
    s=s.replace("fetch('assets/icon-data.json')",setup+"\nfetch('assets/icon-data.json')")
s=s.replace("onboarding:['welcome','goals','companions','success']", "onboarding:['welcome','goals','setup','companions']")
s=s.replace("if(b.hasAttribute('data-date'))", "if(b.hasAttribute('data-onboard-date')){b.closest('.calendar-grid').querySelector('.selected')?.classList.remove('selected');b.classList.add('selected');}if(b.hasAttribute('data-date'))")
p.write_text(s,encoding='utf8')
capture=ROOT/'capture_designs.py'
txt=capture.read_text().replace("'late','ai']", "'late','ai','setup']").replace("'screen_count':25", "'screen_count':26")
capture.write_text(txt)

# Store font licences alongside the bundled preview fonts.
for family in ['dmsans','fraunces']:
    license_file=ROOT/'fonts'/f'{family}-OFL.txt'
    if not license_file.exists():
        try: license_file.write_bytes(urlopen(f'https://raw.githubusercontent.com/google/fonts/main/ofl/{family}/OFL.txt',timeout=20).read())
        except Exception as e: print('Font licence fetch:',family,str(e))

icons=json.loads((ROOT/'assets/icons/manifest.json').read_text())
glyphs=json.loads((ROOT/'assets/icons/existing-glyph-mapping.json').read_text())
for record in icons:
    assert (ROOT/record['file']).exists()
assert len(glyphs)==190
for record in glyphs:
    assert (ROOT/record['asset']).exists()
pet_info=[]
for file in sorted((ROOT/'assets/pets').glob('*.png')):
    im=Image.open(file)
    assert im.mode=='RGBA' and im.getchannel('A').getextrema()[0]==0
    pet_info.append({'file':str(file.relative_to(ROOT)), 'size':im.size,'alpha':True})
(ROOT/'assets/asset-validation.json').write_text(json.dumps({'icons':len(icons),'existing_glyphs_mapped':len(glyphs),'pets':pet_info},indent=2))
print(json.dumps({'icons':len(icons),'glyphs_mapped':len(glyphs),'pets':len(pet_info),'screens':26}))
