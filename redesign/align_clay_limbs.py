from pathlib import Path
import shutil
root=Path(__file__).parent
source=Path('C:/Users/lekhan hr/.codex/generated_images/01a18d17-27c0-7882-bdf7-5804f68d14f8/exec-ffd3c463-bdd3-4968-8381-d861c35f0604.png')
shutil.copyfile(source,root/'assets/pets/limbs/maple-bear.png')
p=root/'build_textured_pet_rigs.py'
s=p.read_text().replace('import json,hashlib','import json,hashlib\nfrom PIL import Image')
start=s.index('            half=clip(')
end=s.index('        else:',start)
s=s[:start]+'''            # Analyze alpha bounds only; the generated PNG itself is not cropped/edited.
            raw=Image.open(root/'assets/pets/limbs'/(s['file']+'.png')).convert('RGBA')
            width,height=raw.size;halfwidth=width//2
            region=raw.getchannel('A').crop((0 if side=='left' else halfwidth,0,halfwidth if side=='left' else width,height))
            bbox=region.getbbox();x0,y0,x1,y1=bbox
            if side=='right':x0+=halfwidth;x1+=halfwidth
            shoulder=s['shoulderL' if side=='left' else 'shoulderR'];handdata=s['handL' if side=='left' else 'handR']
            top=shoulder[1]-8;bottom=handdata[1]+handdata[3]
            left=min(shoulder[0]-12,handdata[0]-handdata[2]);right=max(shoulder[0]+12,handdata[0]+handdata[2])
            sx=(right-left)/((x1-x0)/width*320);sy=(bottom-top)/((y1-y0)/height*320)
            tx=left-x0/width*320*sx;ty=top-(10+y0/height*320)*sy
            half=clip('limb-half-'+side,f'<rect x="{0 if side=="left" else 160}" y="0" width="160" height="340"/>')
            limb=f'<image href="../limbs/{s["file"]}.png" x="0" y="10" width="320" height="320" preserveAspectRatio="none"/>'
            children+=f'<g data-part="arm-{side}"><g transform="translate({tx} {ty}) scale({sx} {sy})"><g clip-path="url(#{half})">{limb}</g></g><g data-part="hand-{side}"/></g>'
''' +s[end:]
p.write_text(s)
print('Clean clay limbs registered to the original shoulder/paw positions.')
