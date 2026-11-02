from pathlib import Path
import shutil,json
root=Path(__file__).parent
generated=Path('C:/Users/lekhan hr/.codex/generated_images/01a18d17-27c0-7882-bdf7-5804f68d14f8')
files={'luna-bunny':'exec-fffc0762-9eb4-4efa-a092-7783cfb5497c.png','miso-cat':'exec-6af7eeee-3903-4e13-a496-9857142a16da.png','pip-fox':'exec-07f7ee2a-5dbc-4d03-a8f4-c23b9edd4ef3.png'}
dest=root/'assets/pets/limbs';dest.mkdir(exist_ok=True)
for name,file in files.items():shutil.copyfile(generated/file,dest/(name+'.png'))
p=root/'build_textured_pet_rigs.py'
s=p.read_text()
start=s.index('    children=layer(')
end=s.index('    eyesclip=',start)
s=s[:start]+'''    children='<g data-part="tail"/>'+layer('body',bodyclip,True)+'<g data-part="foot-left"/><g data-part="foot-right"/>'
    limb_exists=(root/'assets/pets/limbs'/(s['file']+'.png')).exists()
    for side,hand in [('left',handL),('right',handR)]:
        if limb_exists:
            half=clip('limb-half-'+side,f'<rect x="{0 if side=="left" else 160}" y="0" width="160" height="340"/>')
            limb=f'<image href="../limbs/{s["file"]}.png" x="0" y="10" width="320" height="320" preserveAspectRatio="none"/>'
            children+=f'<g data-part="arm-{side}"><g clip-path="url(#{half})">{limb}</g><g data-part="hand-{side}"/></g>'
        else:
            children+=f'<g data-part="arm-{side}"><g clip-path="url(#{keys["arm-"+side]})">{image()}</g><g data-part="hand-{side}"/></g>'
    children+='<g data-part="scarf"/>'
''' +s[end:]
# Loose ear rectangles use the PNG's real alpha edge instead of slicing silhouettes.
s=s.replace("keys={name:pathclip", "s['earL']='M0 0H160V'+str(s['bodytop']/2+30)+'H0Z';s['earR']='M160 0H320V'+str(s['bodytop']/2+30)+'H160Z'\n    keys={name:pathclip")
# Exact original resting picture; articulated layers remain available for activities.
s=s.replace('{children}{head}</g></svg>', '{children}{head}</g><g data-part="original-rest">{image()}</g></svg>')
s=s.replace("'cleanplate':'assets/pets/cleanplates/'+s['file']+'.png',", "'cleanplate':'assets/pets/cleanplates/'+s['file']+'.png','limb_texture':('assets/pets/limbs/'+s['file']+'.png') if limb_exists else None,")
p.write_text(s)
p=root/'pet-support.js'
s=p.read_text()
s=s.replace('p.tailR=0;p.footLY=0;', 'p.tailR=0;p.handL=0;p.handR=0;p.footLY=0;')
needle="const v=Object.fromEntries(Object.entries(this.channels).map(([k,n])=>[k,n.get()]));"
s=s.replace(needle,needle+"\n      if(this.parts['original-rest']){const rest=this.action==='idle';this.parts['original-rest'].style.display=rest?'':'none';this.parts.root.style.visibility=rest?'hidden':'visible';}")
s=s.replace("[def.source_png,def.cleanplate]", "[def.source_png,def.cleanplate,def.limb_texture].filter(Boolean)")
p.write_text(s)
print('Clean limb mattes and the exact original resting artwork are ready.')
