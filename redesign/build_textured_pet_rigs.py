"""Rig the approved PNG textures with SVG masks; never redraw their faces/material."""
from pathlib import Path
import json,hashlib
from PIL import Image
root=Path(__file__).parent
out=root/'assets/pets/textured-rigs';out.mkdir(parents=True,exist_ok=True)
specs=[
 dict(id='luna',file='luna-bunny',name='Luna',species='bunny',head='M72 158C76 123 103 101 161 103C218 101 243 126 244 169L244 199Q226 227 162 227Q88 225 72 197Z',earL='M42 0H149V127H83Z',earR='M167 0H273V130H200Z',bodytop=215,scarf='M61 205H207V258H65Z',armL='M113 225C123 224 141 244 153 263C160 278 164 296 148 299C131 299 126 283 121 271L104 241Z',armR='M201 225C213 231 214 248 202 267C192 282 190 300 175 298C159 294 165 277 174 259L190 230Z',handL=[144,284,18,15],handR=[177,284,17,16],shoulderL=[116,230],shoulderR=[204,230],feetL='M78 263H136V326H78Z',feetR='M190 260H249V326H190Z',tail='M211 240H256V300H211Z',eyes=[[130,174,7.5,11],[195,175,7.5,11]],headPivot=[163,171],earPivots=[[124,116],[202,116]]),
 dict(id='miso',file='miso-cat',name='Miso',species='cat',head='M46 130C49 83 78 56 157 57C233 53 266 80 272 135L272 178Q247 205 158 203Q68 205 46 174Z',earL='M44 20H137V110H50Z',earR='M177 15H268V112H180Z',bodytop=198,scarf='M97 194H239V246H98Z',armL='M106 218C119 220 127 241 139 263C153 280 157 306 137 307C114 308 111 291 107 271L97 236Z',armR='M203 217C217 223 220 240 209 261C198 279 194 308 175 307C155 307 156 285 168 265L187 225Z',handL=[132,295,20,15],handR=[176,295,20,15],shoulderL=[106,222],shoulderR=[207,221],feetL='M73 277H115V310H73Z',feetR='M201 276H241V310H201Z',tail='M230 170H307V291H235Z',eyes=[[120,136,7.5,12],[195,136,7.5,12]],headPivot=[157,146],earPivots=[[98,91],[219,89]]),
 dict(id='maple',file='maple-bear',name='Maple',species='bear',head='M43 102C48 56 77 34 155 34C233 31 269 56 274 107L274 166Q248 198 157 196Q65 195 43 163Z',earL='M38 10H121V91H39Z',earR='M192 8H281V95H197Z',bodytop=187,scarf='M90 181H276V239H93Z',armL='M78 195C97 195 115 214 126 231C138 249 133 264 115 261C98 258 91 243 80 237L65 213Z',armR='M219 194C231 202 225 220 214 233C205 250 197 263 180 261C165 254 170 243 181 229L202 203Z',handL=[119,247,20,16],handR=[185,247,20,16],shoulderL=[84,206],shoulderR=[218,205],feetL='M42 238H127V325H42Z',feetR='M180 237H271V325H180Z',tail='M235 222H276V289H235Z',eyes=[[115,128,8,12],[199,128,8,12]],headPivot=[158,139],earPivots=[[89,70],[228,68]]),
 dict(id='pip',file='pip-fox',name='Pip',species='fox',head='M37 137L58 105Q83 68 151 67Q215 63 237 112L253 140L252 185Q221 204 153 203Q74 203 37 180Z',earL='M40 8H122V137H39Z',earR='M167 8H250V138H174Z',bodytop=197,scarf='M61 193H204V245H64Z',armL='M99 220C113 220 129 242 139 264C147 281 148 312 131 312C109 310 109 289 106 273L90 239Z',armR='M191 220C206 219 212 237 202 262C189 283 187 312 173 312C154 312 155 292 164 268L180 230Z',handL=[132,299,18,15],handR=[174,299,18,15],shoulderL=[103,225],shoulderR=[196,225],feetL='M63 269H114V316H63Z',feetR='M187 265H231V316H187Z',tail='M206 180C238 151 290 159 298 205L301 262Q273 312 207 322L196 275Z',eyes=[[108,157,8,12],[185,157,8,12]],headPivot=[150,149],earPivots=[[94,113],[213,111]])
]
records=[]
for s in specs:
    prefix=s['id']+'-texture'
    defs=[]
    def clip(name,geometry):
        key=f'{prefix}-{name}';defs.append(f'<clipPath id="{key}">{geometry}</clipPath>');return key
    def pathclip(name,path):return clip(name,f'<path d="{path}"/>')
    def ellipseclip(name,e):return clip(name,f'<ellipse cx="{e[0]}" cy="{e[1]}" rx="{e[2]}" ry="{e[3]}"/>')
    def image(clean=False):return f'<image href="../{("cleanplates/" if clean else "")+s["file"]}.png" x="0" y="10" width="320" height="320" preserveAspectRatio="none"/>'
    def layer(name,key,clean=False):return f'<g data-part="{name}"><g clip-path="url(#{key})">{image(clean)}</g></g>'
    s['earL']='M0 0H160V'+str(s['bodytop']/2+30)+'H0Z';s['earR']='M160 0H320V'+str(s['bodytop']/2+30)+'H160Z'
    keys={name:pathclip(name,s[source]) for name,source in [('head','head'),('ear-left','earL'),('ear-right','earR'),('scarf','scarf'),('arm-left','armL'),('arm-right','armR'),('foot-left','feetL'),('foot-right','feetR'),('tail','tail')]}
    handL=ellipseclip('hand-left',s['handL']);handR=ellipseclip('hand-right',s['handR'])
    chin={'luna':228,'miso':205,'maple':198,'pip':205}[s['id']]
    cloth={'luna':'M61 210Q86 199 121 213Q161 222 203 215L199 230L159 245L127 234Q119 252 88 255L89 242L67 248L77 225Z','miso':'M99 199H231V234L211 244L190 229L158 244L112 220Z','maple':'M89 191Q169 206 232 182L272 192L267 230L241 223L230 238L212 219L163 235Z','pip':'M62 200H196L198 222L156 244L111 232L96 244L77 241L78 225L64 231Z'}[s['id']]
    bodyclip=clip('body',f'<rect x="0" y="{chin}" width="320" height="{340-chin}"/><rect x="115" y="{chin-15}" width="88" height="18"/><path d="{cloth}"/>')
    # Complete reconstructed torso sits behind the exact original limbs and face.
    children='<g data-part="tail"/>'+layer('body',bodyclip,True)+'<g data-part="foot-left"/><g data-part="foot-right"/>'
    limb_exists=(root/'assets/pets/limbs'/(s['file']+'.png')).exists()
    for side,hand in [('left',handL),('right',handR)]:
        if limb_exists:
            # Analyze alpha bounds only; the generated PNG itself is not cropped/edited.
            raw=Image.open(root/'assets/pets/limbs'/(s['file']+'.png')).convert('RGBA')
            width,height=raw.size;halfwidth=width//2
            region=raw.getchannel('A').crop((0 if side=='left' else halfwidth,0,halfwidth if side=='left' else width,height))
            bbox=region.point(lambda a:255 if a>96 else 0).getbbox();x0,y0,x1,y1=bbox
            if side=='right':x0+=halfwidth;x1+=halfwidth
            shoulder=s['shoulderL' if side=='left' else 'shoulderR'];handdata=s['handL' if side=='left' else 'handR']
            top=shoulder[1]-8;bottom=handdata[1]+handdata[3]
            left=min(shoulder[0]-12,handdata[0]-handdata[2]);right=max(shoulder[0]+12,handdata[0]+handdata[2])
            sx=(right-left)/((x1-x0)/width*320);sy=(bottom-top)/((y1-y0)/height*320)
            tx=left-x0/width*320*sx;ty=top-(10+y0/height*320)*sy
            half=clip('limb-half-'+side,f'<rect x="{0 if side=="left" else 160}" y="0" width="160" height="340"/>')
            limb=f'<image href="../limbs/{s["file"]}.png" x="0" y="10" width="320" height="320" preserveAspectRatio="none"/>'
            children+=f'<g data-part="arm-{side}"><g transform="translate({tx} {ty}) scale({sx} {sy})"><g clip-path="url(#{half})">{limb}</g></g><g data-part="hand-{side}"/></g>'
        else:
            children+=f'<g data-part="arm-{side}"><g clip-path="url(#{keys["arm-"+side]})">{image()}</g><g data-part="hand-{side}"/></g>'
    children+='<g data-part="scarf"/>'
    eyesclip=clip('eyes',''.join(f'<ellipse cx="{e[0]}" cy="{e[1]}" rx="{e[2]}" ry="{e[3]}"/>'for e in s['eyes']))
    # Closed-eye texture is sampled from the same original forehead, not painted.
    cleanup=f'<g data-part="eye-cleanplate" opacity="0" clip-path="url(#{eyesclip})"><g transform="translate(0 30)">{image()}</g></g>'
    head=f'<g data-part="head">{layer("ear-left",keys["ear-left"])}{layer("ear-right",keys["ear-right"])}<g clip-path="url(#{keys["head"]})">{image()}</g>{cleanup}<g data-part="eyes" clip-path="url(#{eyesclip})">{image()}<g data-part="pupils"/></g><g data-part="blink-lines" opacity="0"/><g data-part="mouth"/></g>'
    content=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 340" role="img" data-pet-rig="{s["id"]}" data-artwork="original-clay-textures" aria-label="{s["name"]}, original clay artwork with articulated texture layers"><defs>{"".join(defs)}</defs><g data-part="shadow"/><g data-part="root">{children}{head}</g><g data-part="original-rest">{image()}</g></svg>'
    target=out/(s['file']+'.svg');target.write_text(content)
    hL,hR=s['handL'][:2],s['handR'][:2]
    joints={'root':[160,285],'body':[160,270],'head':s['headPivot'],'ear-left':s['earPivots'][0],'ear-right':s['earPivots'][1],'arm-left':s['shoulderL'],'arm-right':s['shoulderR'],'hand-left':hL,'hand-right':hR,'foot-left':[110,295],'foot-right':[215,295],'tail':[235,270],'scarf':[160,s['bodytop']+15],'eyes':[(s['eyes'][0][0]+s['eyes'][1][0])/2,(s['eyes'][0][1]+s['eyes'][1][1])/2],'pupils':s['headPivot'],'mouth':s['headPivot']}
    records.append({'id':s['id'],'name':s['name'],'species':s['species'],'file':target.name,'viewBox':[0,0,320,340],'ground':330,'joints':joints,'artwork':'original-clay-textures','source_png':'assets/pets/'+s['file']+'.png','source_sha256':hashlib.sha256((root/'assets/pets'/(s['file']+'.png')).read_bytes()).hexdigest(),'cleanplate':'assets/pets/cleanplates/'+s['file']+'.png','limb_texture':('assets/pets/limbs/'+s['file']+'.png') if limb_exists else None,'note':'Original PNG face/material in clipped layers; generated torso pixels appear behind moving front limbs only. Relative image dependencies must be bundled.'})
(out/'rig-manifest.json').write_text(json.dumps(records,indent=2))
print('Four original-texture SVG puppets and source-integrity manifest written.')
