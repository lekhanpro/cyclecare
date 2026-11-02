from pathlib import Path
root=Path(__file__).parent
p=root/'build_textured_pet_rigs.py'
s=p.read_text().replace('<g data-part="hand-{side}" clip-path="url(#{hand})">{image()}</g>', '<g data-part="hand-{side}"><g clip-path="url(#{hand})">{image()}</g></g>')
p.write_text(s)
p=root/'pet-support.js'
s=p.read_text()
s=s.replace("this.addProp('water',this.parts['hand-right'],184,264);", "const l=def.joints['hand-left'],r=def.joints['hand-right'];this.clay=def.artwork==='original-clay-textures';\n      this.addProp('water',this.parts['hand-right'],this.clay?r[0]-8:184,this.clay?r[1]+8:264);")
s=s.replace("this.addProp('notebook',this.parts['hand-left'],116,244);", "this.addProp('notebook',this.parts['hand-left'],this.clay?l[0]-8:116,this.clay?l[1]-12:244);")
s=s.replace("this.addProp('pencil',this.parts['hand-right'],204,256);", "this.addProp('pencil',this.parts['hand-right'],r[0],r[1]);")
s=s.replace("this.addProp('cookie',this.parts['hand-right'],195,266);", "this.addProp('cookie',this.parts['hand-right'],this.clay?r[0]-9:195,this.clay?r[1]+10:266);")
s=s.replace("this.addProp('pack',this.parts.root,160,250,true);", "this.addProp('pack',this.parts.root,160,this.clay?(l[1]+r[1])/2-4:250,true);")
s=s.replace("this.addProp('blanket',this.parts.root,160,265,true);", "this.addProp('blanket',this.parts.root,160,this.clay?282:265,true);")
s=s.replace("const props=[];const breathHalo", "const props=[];const breathHalo")
needle="if(this.drag){p.headR=this.drag.angle;p.headY=this.drag.y;p.eye=.45;}"
replacement="""if(this.clay){
        p.tailR=0;p.footLY=0;p.footRY=0;p.rootY=0;
        p.headR=clamp(p.headR,-5,5);p.headY=clamp(p.headY,-2,2);
        if(a==='water'){p.armL=-12*clamp(t/1.1,0,1);p.armR=5*clamp(t/1.1,0,1);}
        if(a==='feed'){
          const shoulder=this.def.joints['arm-right'],hand=this.def.joints['hand-right'];
          const mouths={bunny:[163,190],cat:[157,156],bear:[157,152],fox:[147,178]},mouth=mouths[this.def.species];
          const angle=(Math.atan2(mouth[1]-shoulder[1],mouth[0]-shoulder[0])-Math.atan2(hand[1]+10-shoulder[1],hand[0]-9-shoulder[0]))*180/Math.PI;
          p.armR=((angle+540)%360-180)*clamp((t-.4)/1.1,0,1);
        }
      }
      if(this.drag){p.headR=this.drag.angle;p.headY=this.drag.y;p.eye=.45;}"""
s=s.replace(needle,replacement)
s=s.replace("p.scarfR=-p.rootR*.8-clamp(this.channels.armR.getVelocity()*.025,-7,7);", "p.scarfR=this.clay?0:-p.rootR*.8-clamp(this.channels.armR.getVelocity()*.025,-7,7);")
s=s.replace("transform('ear-left',v.earL);transform('ear-right',v.earR);", "transform('ear-left',this.clay?clamp(v.earL,-3,3):v.earL);transform('ear-right',this.clay?clamp(v.earR,-3,3):v.earR);")
s=s.replace("if(this.parts['blink-lines'])", "if(this.parts['eye-cleanplate'])this.parts['eye-cleanplate'].style.opacity=clamp(1-v.eye,0,1);\n      if(this.parts['blink-lines'])")
s=s.replace('`translate(184 264) rotate(${v.propR})`','`translate(${cup.x} ${cup.y}) rotate(${v.propR})`')
needle="this.svg.dataset.poseHead=v.headR.toFixed(2);"
replacement="""if(this.clay&&this.props.pencil){
        const rotate=(x,y,deg)=>{const rad=deg*Math.PI/180;return [x*Math.cos(rad)-y*Math.sin(rad),x*Math.sin(rad)+y*Math.cos(rad)];};
        const sl=this.def.joints['arm-left'],sr=this.def.joints['arm-right'],r=this.def.joints['hand-right'],book=this.props.notebook;
        const a=rotate(book.x+29-sl[0],book.y-10-sl[1],v.armL),b=rotate(r[0]-sr[0],r[1]-sr[1],v.armR);
        const direction=Math.atan2(sl[1]+a[1]-sr[1]-b[1],sl[0]+a[0]-sr[0]-b[0])*180/Math.PI;
        this.props.pencil.position.setAttribute('transform',`translate(${r[0]} ${r[1]}) rotate(${direction-150.7-v.armR-v.handR}) scale(.85)`);
      }
      this.svg.dataset.poseHead=v.headR.toFixed(2);"""
s=s.replace(needle,replacement)
s=s.replace("assets/pets/rigs/rig-manifest.json", "assets/pets/textured-rigs/rig-manifest.json")
s=s.replace("fetch('assets/pets/rigs/'+d.file)", "fetch('assets/pets/textured-rigs/'+d.file)")
old="sources.forEach(text=>templates.push(new DOMParser().parseFromString(text,'image/svg+xml').documentElement));upgrade();"
new="""const preload=[];
    sources.forEach((text,index)=>{
      const svg=new DOMParser().parseFromString(text,'image/svg+xml').documentElement;
      const base=new URL('assets/pets/textured-rigs/'+defs[index].file,location.href);
      svg.querySelectorAll('image').forEach(image=>image.setAttribute('href',new URL(image.getAttribute('href'),base).href));
      templates.push(svg);
    });
    for(const def of defs)for(const path of [def.source_png,def.cleanplate])preload.push(new Promise(resolve=>{const image=new Image();image.onload=resolve;image.onerror=resolve;image.src=path;}));
    await Promise.all(preload);upgrade();"""
s=s.replace(old,new)
s=s.replace('href="assets/pets/rigs/${pet[0]}.svg" download>SVG asset', 'href="assets/pets/${pet[0]}.png" download>Original art')
s=s.replace('Articulated SVGs with blinking, paws that hold objects, planted feet and spring follow-through.', 'Original soft-clay artwork, with moving paws, helpful gestures and spring follow-through.')
p.write_text(s)
p=root/'design.js';p.write_text(p.read_text().replace('pet-support-6','clay-pets-7'))
p=root/'index.html';p.write_text(p.read_text().replace('pet-support-6','clay-pets-7'))
print('Original clay textures wired into the useful spring animations.')
