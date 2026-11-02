"""Original, layered SVG companions derived from CycleCare's approved silhouettes.

Every animated part keeps full-artboard coordinates. No raster is embedded.
"""
from pathlib import Path
import json
import xml.etree.ElementTree as ET

ROOT = Path(__file__).parent / 'assets' / 'pets' / 'rigs'
ROOT.mkdir(parents=True, exist_ok=True)

PETS = [
    dict(id='luna',file='luna-bunny.svg',name='Luna',species='bunny',fur='#f5e8d5',light='#fff9ef',shade='#d8bda0',deep='#c3a185',belly='#fff4e4',inner='#e8af9b',scarf='#929c76',scarfLight='#b9bd98',scarfDark='#727f5e',eyes='#57392c',nose='#bd8376'),
    dict(id='miso',file='miso-cat.svg',name='Miso',species='cat',fur='#a5b4c9',light='#dce3eb',shade='#7e90a9',deep='#6d7e95',belly='#f8ecdc',inner='#e8b0a8',scarf='#cc8f89',scarfLight='#e8b4aa',scarfDark='#b37273',eyes='#51372e',nose='#d18e89'),
    dict(id='maple',file='maple-bear.svg',name='Maple',species='bear',fur='#c58b58',light='#e6b681',shade='#a66c40',deep='#8f5a36',belly='#f3dabb',inner='#e0bd93',scarf='#8d9871',scarfLight='#b0ba90',scarfDark='#6b795a',eyes='#51301f',nose='#69402a'),
    dict(id='pip',file='pip-fox.svg',name='Pip',species='fox',fur='#dc8b59',light='#f6b27e',shade='#bd6845',deep='#9a543e',belly='#fff0d9',inner='#f5dabe',scarf='#b57a79',scarfLight='#d49a92',scarfDark='#965f64',eyes='#57372c',nose='#63412e'),
]

JOINTS = {'root':[160,275],'body':[160,240],'head':[160,155],
          'ear-left':[124,108],'ear-right':[196,108],
          'arm-left':[112,218],'arm-right':[208,218],
          'hand-left':[116,256],'hand-right':[204,256],
          'foot-left':[129,286],'foot-right':[191,286],
          'tail':[209,264],'scarf':[160,210],
          'eyes':[160,153],'pupils':[160,153],
          'blink-lines':[160,153],'mouth':[160,179]}

def gradient(p, key, a, b, c=None):
    c = c or b
    return f'<radialGradient id="{p}-{key}" cx="32%" cy="22%" r="85%"><stop stop-color="{a}"/><stop offset=".55" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></radialGradient>'

def group(part, contents, extra=''):
    return f'<g data-part="{part}" {extra}>{contents}</g>'

def draw(p):
    a=p['id'];sp=p['species'];url=lambda key:f'url(#{a}-{key})'
    defs=''.join([
        gradient(a,'fur',p['light'],p['fur'],p['shade']),
        gradient(a,'fur-deep',p['fur'],p['shade'],p['deep']),
        gradient(a,'cream','#fff9ee',p['belly'],p['shade']),
        gradient(a,'inner','#f5c7b8',p['inner'],p['shade']),
        gradient(a,'scarf',p['scarfLight'],p['scarf'],p['scarfDark']),
        gradient(a,'eye','#8c6250',p['eyes'],'#3e281f'),
        f'<radialGradient id="{a}-blush"><stop stop-color="#e79e8c" stop-opacity=".48"/><stop offset="1" stop-color="#e79e8c" stop-opacity="0"/></radialGradient>',
        f'<filter id="{a}-soft-shadow" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="3" stdDeviation="2.4" flood-color="#70513f" flood-opacity=".13"/></filter>',
        f'<filter id="{a}-ground-blur"><feGaussianBlur stdDeviation="3"/></filter>',
    ])
    edge=f'stroke="{p["shade"]}" stroke-width=".65"'
    face_shape='M82 146C81 112 108 91 160 92C212 91 239 112 238 146C243 190 215 210 160 211C105 210 77 190 82 146Z'
    if sp=='bear':face_shape='M80 145C80 110 105 87 160 88C215 87 240 110 240 145C246 191 216 215 160 215C104 215 74 191 80 145Z'
    if sp=='fox':face_shape='M79 145C83 112 111 94 160 95C209 94 237 112 241 145L249 166C245 191 213 208 160 211C107 208 75 191 71 166L79 145Z'
    defs+=f'<clipPath id="{a}-face-clip"><path d="{face_shape}"/></clipPath>'

    # A grounded, articulated tail remains behind body and paws.
    if sp=='bunny':
        tail=f'<circle cx="216" cy="266" r="19" fill="{url("fur")}" {edge}/><ellipse cx="212" cy="260" rx="8" ry="6" fill="{p["light"]}" opacity=".35"/>'
    elif sp=='cat':
        tail=f'<path d="M203 279C245 280 259 248 251 224C246 207 248 198 259 192C271 185 284 198 280 211C277 220 270 218 269 226C281 267 251 298 210 290Z" fill="{url("fur-deep")}" {edge}/><path d="M256 224C250 206 252 198 260 195" fill="none" stroke="{p["light"]}" stroke-width="4" opacity=".28" stroke-linecap="round"/>'
    elif sp=='bear':
        tail=f'<circle cx="211" cy="266" r="15" fill="{url("fur-deep")}" {edge}/>'
    else:
        tail=f'<path d="M200 286C219 261 214 225 240 210C260 198 285 208 291 230C297 258 276 294 236 301C220 304 207 299 200 286Z" fill="{url("fur")}" {edge}/><path d="M240 210C261 198 285 208 291 230C286 237 279 240 271 238L268 247L257 240L246 248L240 236L228 236C229 224 233 216 240 210Z" fill="{url("cream")}"/><path d="M223 283C245 275 255 258 260 243" stroke="{p["light"]}" stroke-width="2.5" opacity=".22" fill="none" stroke-linecap="round"/>'

    body=f'<path d="M115 210C91 233 101 285 117 298C137 310 183 310 203 298C219 285 229 233 205 210C185 197 135 197 115 210Z" fill="{url("fur")}" {edge}/><ellipse cx="160" cy="259" rx="35" ry="43" fill="{url("cream")}" opacity=".95"/><ellipse cx="144" cy="242" rx="15" ry="22" fill="{p["light"]}" opacity=".15"/>'
    if sp=='fox':
        body+=f'<path d="M134 220L141 237L149 232L160 247L169 232L179 238L187 220Z" fill="{p["belly"]}"/>'

    def foot(left):
        x=129 if left else 191;angle=-13 if left else 13
        fur=url('fur-deep') if sp=='fox' else url('fur')
        inside=f'<ellipse cx="{x}" cy="288" rx="26" ry="20" fill="{fur}" {edge}/><path d="M{x-14} 279q-2 5 0 8M{x-5} 276q-2 5 0 8" fill="none" stroke="{p["deep"]}" stroke-opacity=".3" stroke-width="1.3" stroke-linecap="round"/>'
        if sp in ['bunny','bear']:
            inside+=f'<ellipse cx="{x}" cy="293" rx="12" ry="10" fill="{p["inner"] if sp=="bunny" else p["belly"]}" opacity=".85"/>'
        if sp=='bear':
            inside+=''.join(f'<ellipse cx="{x+dx}" cy="279" rx="3.6" ry="4.3" fill="{p["belly"]}"/>' for dx in [-10,0,10])
        return group('foot-left' if left else 'foot-right',f'<g transform="rotate({angle} {x} 286)">{inside}</g>')

    def arm(left):
        part='arm-left' if left else 'arm-right';hand='hand-left' if left else 'hand-right'
        if left:
            path='M116 211C102 208 96 222 99 237L104 255C107 267 122 273 131 264C139 256 135 248 132 237L128 220C126 214 121 211 116 211Z'
            x=116
        else:
            path='M204 211C218 208 224 222 221 237L216 255C213 267 198 273 189 264C181 256 185 248 188 237L192 220C194 214 199 211 204 211Z'
            x=204
        fingers=f'<path d="M{x-5} 259v5M{x+2} 260v5" stroke="{p["deep"]}" stroke-opacity=".28" stroke-width="1.2" stroke-linecap="round"/>'
        handfill=url('fur-deep') if sp=='fox' else url('cream') if sp=='cat' else url('fur')
        palm=f'<ellipse cx="{x}" cy="256" rx="15" ry="13" fill="{handfill}"/>{fingers}'
        return group(part,f'<path d="{path}" fill="{url("fur")}" {edge}/>'+group(hand,palm))

    knotx=124 if sp in ['bunny','fox'] else 198
    scarf=f'<path d="M116 205C138 211 183 212 205 205L197 222C186 228 176 230 163 236C145 229 127 222 116 212Z" fill="{url("scarf")}" stroke="{p["scarfDark"]}" stroke-width=".5"/><path d="M125 210C144 218 177 220 194 211" fill="none" stroke="{p["scarfLight"]}" stroke-width="2" opacity=".7"/>'
    if knotx==124:
        scarf+=f'<path d="M124 211C109 197 97 200 90 207C98 218 110 221 123 216C107 219 101 231 104 242C120 236 128 224 127 215Z" fill="{url("scarf")}"/><path d="M121 215L103 208M122 217L111 234" fill="none" stroke="{p["scarfDark"]}" stroke-opacity=".4" stroke-width="1.1"/>'
    else:
        scarf+=f'<path d="M197 212C211 198 224 203 231 210C224 221 211 223 198 217C214 222 222 234 217 244C201 236 194 223 195 215Z" fill="{url("scarf")}"/><path d="M200 215L219 211M199 219L212 237" fill="none" stroke="{p["scarfDark"]}" stroke-opacity=".4" stroke-width="1.1"/>'
    scarf+=f'<ellipse cx="{knotx}" cy="213" rx="7.2" ry="8" fill="{url("scarf")}" stroke="{p["scarfDark"]}" stroke-width=".5"/>'

    if sp=='bunny':
        ears=[]
        for left in [True,False]:
            x=124 if left else 196;sign=-1 if left else 1
            outer=f'<path d="M{x-12} 114C{x-31} 83 {x-29} 22 {x-11} 20C{x+14} 17 {x+22} 80 {x+11} 115Z" fill="{url("fur")}" {edge}/><path d="M{x-6} 103C{x-20} 73 {x-21} 37 {x-10} 34C{x+3} 31 {x+12} 74 {x+5} 104Z" fill="{url("inner")}"/>'
            ears.append(group('ear-left' if left else 'ear-right',f'<g transform="rotate({sign*11} {x} 108)">{outer}</g>'))
    elif sp=='bear':
        ears=[group('ear-left',f'<circle cx="108" cy="101" r="23" fill="{url("fur-deep")}" {edge}/><circle cx="108" cy="101" r="13" fill="{url("cream")}"/>'),group('ear-right',f'<circle cx="212" cy="101" r="23" fill="{url("fur-deep")}" {edge}/><circle cx="212" cy="101" r="13" fill="{url("cream")}"/>')]
    else:
        fox=sp=='fox';top=48 if fox else 67
        ears=[]
        for left in [True,False]:
            x=111 if left else 209;sign=-1 if left else 1
            outer=f'<path d="M{x-24} 124C{x-33} 103 {x-30} {top} {x-16} {top}C{x-6} {top} {x+19} 91 {x+26} 116Z" fill="{url("fur-deep")}" {edge}/><path d="M{x-16} 110C{x-22} 94 {x-22} {top+13} {x-15} {top+12}C{x-8} {top+12} {x+7} 93 {x+15} 112Z" fill="{url("inner") if sp=="cat" else url("cream")}"/>'
            ears.append(group('ear-left' if left else 'ear-right',f'<g transform="rotate({sign*8} {x} 108)">{outer}</g>'))

    face=f'<path d="{face_shape}" fill="{url("fur")}" {edge}/>'
    if sp=='cat':
        face+=f'<g clip-path="url(#{a}-face-clip)"><path d="M77 172C101 153 119 170 139 164L160 139L181 164C201 171 223 153 243 174L244 215H76Z" fill="{url("cream")}"/></g>'
    elif sp=='fox':
        face+=f'<g clip-path="url(#{a}-face-clip)"><path d="M67 159C101 168 100 137 123 151C143 161 145 175 160 180C175 175 177 160 197 151C220 137 219 169 253 159L247 179L237 181L244 187L223 200L221 207L160 222L99 207L97 200L76 187L83 181L73 179Z" fill="{url("cream")}"/></g>'
    elif sp=='bear':
        face+=f'<ellipse cx="160" cy="177" rx="32" ry="27" fill="{url("cream")}"/>'
    face+=f'<ellipse cx="111" cy="175" rx="20" ry="16" fill="{url("blush")}"/><ellipse cx="209" cy="175" rx="20" ry="16" fill="{url("blush")}"/>'
    if sp=='bear':eyex=[129,191]
    else:eyex=[131,189]
    eyes=''.join(f'<ellipse cx="{x}" cy="153" rx="5.6" ry="9.3" fill="{url("eye")}"/>' for x in eyex)
    pupils=''.join(f'<ellipse cx="{x+.2}" cy="154" rx="3.5" ry="6.1" fill="{p["eyes"]}"/><ellipse cx="{x-1.1}" cy="149.7" rx="1.15" ry="1.8" fill="#fff7e9" opacity=".6"/>' for x in eyex)
    blink=''.join(f'<path d="M{x-5.5} 154Q{x} 159 {x+5.5} 154" fill="none" stroke="{p["eyes"]}" stroke-width="2.1" stroke-linecap="round"/>' for x in eyex)
    face+=group('eyes',eyes+group('pupils',pupils))
    face+=group('blink-lines',blink,'opacity="0"')
    if sp=='bear':
        face+=f'<ellipse cx="160" cy="169" rx="8" ry="6.5" fill="{url("eye")}"/>'
        mouth=f'<path d="M150 181Q160 192 170 181" fill="none" stroke="{p["eyes"]}" stroke-width="2.4" stroke-linecap="round"/>'
    else:
        face+=f'<path d="M154 169C154 164 166 164 166 169C165 173 161 174 160 174C159 174 155 173 154 169Z" fill="{p["nose"]}"/><ellipse cx="158" cy="166.9" rx="2.6" ry="1" fill="#fff6df" opacity=".3"/>'
        mouth=f'<path d="M160 173V178M149 178Q154 187 160 178Q166 187 171 178" fill="none" stroke="{p["eyes"]}" stroke-width="1.8" stroke-linecap="round"/>'
    if sp=='cat':
        face+=f'<path d="M91 170L75 166M90 178L73 179M229 170L245 166M230 178L247 179" fill="none" stroke="{p["eyes"]}" stroke-opacity=".65" stroke-width="1.6" stroke-linecap="round"/>'
    face+=group('mouth',mouth)
    head=group('head',''.join(ears)+face,f'filter="url(#{a}-soft-shadow)"')
    layers=group('tail',tail)+group('body',body)+foot(True)+foot(False)+arm(True)+arm(False)+group('scarf',scarf)+head
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 340" role="img" aria-labelledby="{a}-title" data-pet-rig="{a}"><title id="{a}-title">{p['name']}, the {sp} companion, articulated vector artwork</title><defs>{defs}</defs><ellipse data-part="shadow" cx="160" cy="305" rx="65" ry="8" fill="#6b4a35" opacity=".13" filter="url(#{a}-ground-blur)"/>{group('root',layers)}</svg>'''

def main():
    manifest=[]
    for p in PETS:
        svg=draw(p)
        parsed=ET.fromstring(svg)
        parts=[e.get('data-part') for e in parsed.iter() if e.get('data-part')]
        assert set(JOINTS)<=set(parts),set(JOINTS)-set(parts)
        (ROOT/p['file']).write_text(svg,encoding='utf-8')
        joints=dict(JOINTS)
        if p['species'] in ['cat','fox']:
            joints.update({'ear-left':[111,108],'ear-right':[209,108]})
        elif p['species']=='bear':
            joints.update({'ear-left':[110,111],'ear-right':[210,111]})
        manifest.append({'file':p['file'],'name':p['name'],'id':p['id'],'species':p['species'],'viewBox':[0,0,320,340],'ground':302,'joints':joints,'parts':parts,'palette':{k:p[k] for k in ['fur','light','shade','belly','scarf','scarfLight','scarfDark']},'notes':'All groups use full-artboard coordinates. Rotate/translate around the joint with transform-box:view-box. Head contains ears/eyes/mouth; arms contain hands. Source scarf colors retained.'})
    (ROOT/'rig-manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
    cards=''.join(f'<article><div class="pet">{(ROOT/p["file"]).read_text()}</div><h2>{p["name"]}</h2><p>{p["species"].title()} · articulated SVG</p></article>' for p in PETS)
    (ROOT/'preview.html').write_text('<!doctype html><meta charset="utf-8"><title>CycleCare articulated companion assets</title><style>*{box-sizing:border-box}body{margin:0;background:#f6f1eb;color:#493740;font:14px sans-serif;padding:30px}h1{font:32px Georgia;margin:0 0 8px}header p{color:#8c797f}main{display:grid;grid-template-columns:repeat(4,1fr);gap:18px;margin-top:24px}article{background:#fffdfa;border:1px solid #e9e0d8;border-radius:24px;padding:12px;text-align:center}svg{width:100%;max-height:370px;display:block}h2{font:25px Georgia;margin:0 0 7px}article p{color:#8c797f;font-size:12px}</style><header><h1>Good company. Ready to move.</h1><p>Original layered vector companions · independent head, ears, face, arms, hands, feet, scarf and tail</p></header><main>'+cards+'</main>',encoding='utf-8')
    print('Created four articulated SVGs and manifest:',ROOT)

if __name__=='__main__':
    main()
    import sys
    if '--render' in sys.argv:
        from playwright.sync_api import sync_playwright
        with sync_playwright() as p:
            browser=p.chromium.launch(channel='msedge',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
            page=browser.new_page(viewport={'width':1280,'height':600},device_scale_factor=1.5)
            page.goto((ROOT/'preview.html').as_uri())
            page.screenshot(path=str(ROOT/'rigs-preview.png'),full_page=True)
            browser.close()
        print('Rendered rigs-preview.png')
