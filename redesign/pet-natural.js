/* Continuous original-image mesh + local, authored MP4 actions.
   No cutout limbs, replacement faces, external uploads or health data. */
window.petNaturalEngineReady = import('./vendor/three-module.min.js').then(THREE => {
  const clamp=(n,a,b)=>Math.max(a,Math.min(b,n));
  const smooth=n=>{n=clamp(n,0,1);return n*n*(3-2*n);};
  const gaussian=(x,y,cx,cy,rx,ry)=>Math.exp(-(((x-cx)/rx)**2+((y-cy)/ry)**2));
  const lengths={water:4.8,checkin:4.8,comfort:4.8,stretch:6,rest:6,feed:4.8,cuddle:4.8,celebrate:4.8,breathe:10};
  const instances=new Set();
  class NaturalPet {
    constructor(svg,def,actor){
      this.svg=svg;this.def=def;this.actor=actor;this.stage=svg.closest('.support-stage');
      this.time=0;this.action='idle';this.contact=null;this.reaction=null;this.reactionTime=0;this.offset=0;this.velocity=0;this.token=0;this.finished=false;this.disposed=false;
      this.renderer=new THREE.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer:params.has('renderPet')});
      this.renderer.setPixelRatio(Math.min(devicePixelRatio,2));this.renderer.setSize(320,340,false);
      this.renderer.outputColorSpace=THREE.SRGBColorSpace;this.renderer.setClearColor(0x000000,0);
      this.canvas=this.renderer.domElement;this.canvas.className='natural-pet-canvas';
      this.canvas.setAttribute('role','button');this.canvas.tabIndex=0;
      this.canvas.setAttribute('aria-label',`${def.name}: stroke the head, touch an ear or tap a paw. Press Enter for a gentle greeting.`);
      this.scene=new THREE.Scene();this.camera=new THREE.OrthographicCamera(0,320,340,0,.1,2000);this.camera.position.z=1000;
      this.scene.add(new THREE.AmbientLight(0xffffff,2));const sun=new THREE.DirectionalLight(0xfff5e8,2.4);sun.position.set(-150,350,600);this.scene.add(sun);
      this.geometry=new THREE.PlaneGeometry(320,320,56,56);this.geometry.translate(160,170,0);
      this.base=this.geometry.attributes.position.array.slice();
      this.material=new THREE.MeshBasicMaterial({transparent:true,depthWrite:false,toneMapped:false});
      this.mesh=new THREE.Mesh(this.geometry,this.material);this.mesh.frustumCulled=false;this.scene.add(this.mesh);
      this.createCareObjects();
      this.video=document.createElement('video');this.video.className='natural-pet-film';this.video.muted=true;this.video.playsInline=true;this.video.preload='none';this.video.setAttribute('aria-hidden','true');this.video.disablePictureInPicture=true;
      this.video.addEventListener('ended',()=>{this.finished=true;this.hideFilm();});
      this.video.addEventListener('error',()=>this.hideFilm());
      this.stage.append(this.canvas,this.video);
      this.hint=document.createElement('span');this.hint.className='natural-pet-hint';this.hint.setAttribute('aria-live','polite');this.hint.textContent='Stroke the head · touch an ear · tap a paw';this.stage.append(this.hint);
      this.ready=new THREE.TextureLoader().loadAsync(def.source_png).then(texture=>{
        if(this.disposed){texture.dispose();return;}
        texture.colorSpace=THREE.SRGBColorSpace;texture.minFilter=THREE.LinearFilter;this.material.map=texture;this.material.needsUpdate=true;
        this.draw(0,true);this.stage.dataset.naturalPet='ready';this.svg.style.visibility='hidden';
      }).catch(()=>{this.dispose();this.actor.natural=null;this.actor.staticOriginal=true;this.svg.style.visibility='';this.svg.querySelector('[data-part=root]').style.visibility='hidden';});
      this.bind();instances.add(this);
    }
    enabled(){return window.CycleCarePets?.enabled()&&!document.hidden&&this.actor.visible;}
    hideFilm(){this.video.pause();this.stage.dataset.film='off';}
    createCareObjects(){
      this.careObjects={};
      const mat=color=>new THREE.MeshStandardMaterial({color,roughness:.92,metalness:0});
      const add=(parent,geometry,material,x=0,y=0,z=0)=>{const mesh=new THREE.Mesh(geometry,material);mesh.position.set(x,y,z);parent.add(mesh);return mesh;};
      const clay=mat('#ced8ca'),page=mat('#fff8e9'),brown=mat('#ba8e62'),ink=mat('#b6bfad');
      const group=name=>{const g=new THREE.Group();g.position.set(257,61,20);this.scene.add(g);this.careObjects[name]=g;return g;};
      const water=group('water');water.rotation.x=.32;
      add(water,new THREE.CylinderGeometry(13,10,29,32),clay,0,15);
      const handle=add(water,new THREE.TorusGeometry(8,2.7,12,32),clay,15,16);handle.scale.x=.8;
      const rim=add(water,new THREE.TorusGeometry(11,1.5,12,32),clay,0,30);rim.rotation.x=Math.PI/2;
      const liquid=add(water,new THREE.CircleGeometry(10,32),mat('#88b5b3'),0,30.2);liquid.rotation.x=-Math.PI/2;
      const book=group('checkin');book.position.y=72;book.rotation.z=-.14;
      add(book,new THREE.BoxGeometry(37,46,4),brown);add(book,new THREE.BoxGeometry(32,40,1),page,0,0,2.6);
      for(let i=0;i<4;i++)add(book,new THREE.BoxGeometry(22,1,1),ink,0,10-i*7,3.3);
      const pencil=add(book,new THREE.CylinderGeometry(1.4,1.4,31,10),brown,18,0,6);pencil.rotation.z=-.45;
      this.writingPencil=pencil;
      for(const name of ['comfort','rest']){
        const pillow=group(name);pillow.position.set(250,51,20);const m=mat(name==='comfort'?'#c7a8b0':'#aabbaf');
        const cushion=add(pillow,new THREE.SphereGeometry(1,32,20),m);cushion.scale.set(28,11,8);cushion.rotation.z=.1;
      }
      const feed=group('feed');feed.position.set(251,51,20);
      const biscuit=add(feed,new THREE.CylinderGeometry(13,13,4,32),mat('#d5af79'),0,2);biscuit.rotation.x=.9;
      for(const [x,y]of [[-5,5],[5,2],[0,-5]])add(biscuit,new THREE.SphereGeometry(1.4,8,8),brown,x,2.2,y);
    }
    play(action){
      this.action=action;this.time=0;this.finished=false;this.reaction=null;const token=++this.token;this.hideFilm();
      if(!this.enabled())this.draw(.8,true);
      if(action==='idle'||!window.CycleCarePets?.enabled()||params.has('renderPet'))return;
      this.video.src=`assets/pets/films/${this.def.id}/${action}.mp4`;
      let started=false;this.pendingFilm=()=>{
        if(started||token!==this.token||this.contact||!this.enabled())return;started=true;
        if(this.time<this.video.duration)this.video.currentTime=this.time;
        this.video.play().then(()=>{if(token===this.token&&this.enabled()&&!this.contact)this.stage.dataset.film='on';else this.hideFilm();}).catch(()=>this.hideFilm());
      };
      this.video.oncanplay=this.pendingFilm;
      this.video.load();
    }
    step(dt,enabled){
      if(this.disposed)return;
      if(!enabled){this.video.pause();return;}
      this.time+=dt;this.reactionTime+=dt;
      if(this.pendingFilm&&this.video.readyState>=3)this.pendingFilm();
      if(this.contact){this.contactAge+=dt;if(this.contactAge>.55&&this.contact.kind==='head'&&this.reaction!=='stroke'){this.reaction='hold';this.reactionTime=.35;this.announce('A quiet moment, leaning into your hand.');}}
      if(this.stage.dataset.film==='on'){
        if(this.video.paused&&!this.video.ended)this.video.play().catch(()=>this.hideFilm());
        return;
      }
      // Critically damped touch response. Very small displacement; never drag anatomy.
      const target=this.contact?clamp(this.contact.dx*.055,-2,2):0;
      const h=Math.min(dt,.025);this.velocity+=(target-this.offset)*180*h-this.velocity*26*h;this.offset+=this.velocity*h;
      this.draw(this.time);
    }
    draw(t,still=false){
      const def=this.def,j=def.joints,head=j.head,chin=j.scarf[1]-7;
      const duration=lengths[this.action]||4.8;
      const envelope=this.action==='idle'?0:smooth(t/.7)*(1-smooth((t-(duration-.9))/.9));
      const quiet=still?0:Math.sin(t*2*Math.PI/4.6)*.5;
      for(const [name,g]of Object.entries(this.careObjects)){g.visible=name===this.action&&envelope>.005;g.scale.setScalar(.96+.04*envelope);}
      if(this.writingPencil)this.writingPencil.rotation.z=-.45+Math.sin(t*3)*.04*envelope;
      let tilt=0,nod=0,chest=quiet*.003,ear=0,paw=0,lean=0;
      switch(this.action){
        case 'water':tilt=-1.8*envelope;nod=Math.sin(t*1.3)*.9*envelope;paw=-2*envelope;break;
        case 'checkin':nod=(.8+Math.sin(t*2.5)*.65)*envelope;tilt=.9*envelope;break;
        case 'comfort':tilt=1.9*envelope;chest+=.009*envelope;break;
        case 'stretch':chest+=.025*envelope;paw=-4*envelope;nod=-1.1*envelope;break;
        case 'rest':tilt=2.3*envelope;nod=1.4*envelope;break;
        case 'feed':nod=Math.sin(t*5)*.8*envelope;paw=-2.5*envelope;break;
        case 'cuddle':tilt=-2*envelope;lean=1.5*envelope;break;
        case 'celebrate':ear=Math.sin(t*4)*2*envelope;paw=-Math.max(0,Math.sin(t*3))*3*envelope;break;
        case 'breathe':{
          const b=t%10,amount=t>=30?0:b<4?(1-Math.cos(b/4*Math.PI))/2:(1+Math.cos((b-4)/6*Math.PI))/2;
          chest=amount*.025;nod=-amount*.8;break;
        }
      }
      let local=null;
      if(this.reaction){
        const r=this.reactionTime,e=smooth(r/.14)*(1-smooth((r-.55)/.85));
        if(this.reaction==='ear'){ear+=Math.sin(r*8)*3*e;tilt+=this.side*.7*e;}
        else if(this.reaction==='paw'){paw-=3.5*Math.sin(Math.min(r/.7,1)*Math.PI);nod+=.6*e;}
        else if(this.reaction==='stroke'||this.reaction==='hold'){tilt+=this.side*1.5*e;lean+=this.side*.8*e;}
        else {nod+=1.5*e;ear+=1.2*e;}
        if(r>1.5)this.reaction=null;
      }
      if(this.contact){local=this.contact;tilt+=this.offset*.6;}
      const angle=tilt*Math.PI/180,position=this.geometry.attributes.position;
      for(let i=0;i<position.count;i++){
        const bx=this.base[i*3],by=340-this.base[i*3+1];let x=bx,y=by;
        // One connected mesh and broad weights retain painted shading and silhouette.
        const hw=1-smooth((by-(chin-22))/40),ground=1-smooth((by-285)/34);
        const dx=bx-head[0],dy=by-(chin-5);
        x+=(dx*(Math.cos(angle)-1)-dy*Math.sin(angle))*hw+lean*ground;
        y+=(dx*Math.sin(angle)+dy*(Math.cos(angle)-1))*hw+nod*hw;
        const torso=gaussian(bx,by,160,(chin+300)/2,67,46);
        x+=(bx-160)*chest*torso;y-=(300-by)*chest*torso;
        const ej=j[this.side>0?'ear-right':'ear-left'];const ew=gaussian(bx,by,ej[0]+(this.side>0?16:-16),ej[1]-40,35,48);
        x+=ear*ew;y-=Math.abs(ear)*.25*ew;
        const hp=j[this.side<0?'hand-left':'hand-right'];
        const pw=gaussian(bx,by,hp[0],hp[1],24,29);y+=paw*pw;
        if(local){const w=gaussian(bx,by,local.x,local.y,30,28);y+=Math.min(1.5,this.contactAge*5)*w;x+=this.offset*w;}
        position.setXYZ(i,x,340-y,0);
      }
      position.needsUpdate=true;this.renderer.render(this.scene,this.camera);
    }
    announce(text){this.hint.textContent=text;this.stage.dataset.touchResponse=this.reaction||'contact';}
    point(event){const b=this.canvas.getBoundingClientRect();return {x:(event.clientX-b.left)/b.width*320,y:(event.clientY-b.top)/b.height*340};}
    bind(){
      const c=this.canvas;
      c.addEventListener('pointerdown',e=>{
        if(e.button!==0)return;
        ++this.token;this.hideFilm();this.finished=true;this.action=this.actor.action==='breathe'?'breathe':'idle';this.time=this.action==='breathe'?this.actor.elapsed:0;
        const p=this.point(e),head=this.def.joints.head,chin=this.def.joints.scarf[1]-7;
        this.side=p.x<160?-1:1;
        const kind=p.y<head[1]-.28*(chin-head[1])?'ear':p.y>chin+25?'paw':'head';
        this.contact={...p,startX:e.clientX,startY:e.clientY,dx:0,dy:0,kind,id:e.pointerId};this.contactAge=0;
        this.reaction=kind;this.reactionTime=0;this.announce(kind==='ear'?'A tiny ear hello.':kind==='paw'?'A little paw hello.':'Hello, you.');
        c.setPointerCapture(e.pointerId);
      });
      c.addEventListener('pointermove',e=>{
        if(!this.contact||e.pointerId!==this.contact.id)return;
        this.contact.dx=e.clientX-this.contact.startX;this.contact.dy=e.clientY-this.contact.startY;
        if(Math.abs(this.contact.dx)>10&&Math.abs(this.contact.dx)>Math.abs(this.contact.dy)&&this.contact.kind==='head'){
          const p=this.point(e);this.contact.x=p.x;this.contact.y=p.y;
          this.reaction='stroke';this.reactionTime=.2;this.side=Math.sign(this.contact.dx)||1;this.announce('That feels lovely. A gentle head stroke.');
        }
      });
      const release=e=>{
        if(!this.contact||e.pointerId!==this.contact.id)return;
        const kind=this.contact.kind,stroke=this.reaction==='stroke';this.contact=null;
        if(e.type==='pointercancel'){this.reaction=null;this.hint.textContent='Stroke the head · touch an ear · tap a paw';return;}
        this.reaction=stroke?'stroke':kind;this.reactionTime=0;
        this.announce(stroke?'A little lean into your hand.':kind==='paw'?'A soft paw tap back.':kind==='ear'?'A tiny flick, then settle.':'A small nod, just for you.');
      };
      c.addEventListener('pointerup',release);c.addEventListener('pointercancel',release);c.addEventListener('lostpointercapture',()=>{this.contact=null;});
      c.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();++this.token;this.hideFilm();this.action=this.actor.action==='breathe'?'breathe':'idle';this.reaction='head';this.reactionTime=0;this.announce('A small nod, just for you.');}});
    }
    pause(){this.video.pause();}
    dispose(){this.disposed=true;++this.token;this.hideFilm();this.video.removeAttribute('src');this.video.load();this.canvas.remove();this.video.remove();this.hint.remove();this.scene.traverse(n=>{n.geometry?.dispose();if(n.material){n.material.map?.dispose();n.material.dispose();}});this.renderer.dispose();instances.delete(this);}
  }
  window.CycleCareNatural={create:(svg,def,actor)=>{try{return new NaturalPet(svg,def,actor);}catch(error){console.warn('Pet mesh unavailable; original artwork retained.',error);return null;}},instances,lengths};
});
