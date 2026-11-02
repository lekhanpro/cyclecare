/* Articulated SVG companions. Motion springValue supplies mass/damping/stiffness.
   All prompts and care routes are review prototypes; no reminder is scheduled here. */
(()=>{
  const M=window.Motion,NS='http://www.w3.org/2000/svg';
  if(!M?.springValue)throw new Error('The bundled Motion spring engine did not load.');
  const ACTIONS={
    idle:{label:'Here with you',icon:'paw',title:'A little help, when you need it.',copy:'Pick a moment below. Your companion can help you get started.',next:'',route:''},
    breathe:{label:'Breathe together',icon:'waves',title:'One slow breath together.',copy:'Follow at your own pace. You can stop whenever you like.',next:'Finish breathing',route:'',duration:30},
    water:{label:'Water break',icon:'water',title:'A small water break?',copy:'A quiet nudge to pause. Take a sip if you would like.',next:'Open hydration log',route:'log',duration:9},
    checkin:{label:'Daily check-in',icon:'notes',title:'How are you feeling today?',copy:'A small nod of encouragement. A few words are enough.',next:'Start my check-in',route:'log',duration:10},
    comfort:{label:'A little comfort',icon:'pain',title:'Make room for some comfort.',copy:'A soft warm-pack moment, with space to note how you feel.',next:'Open pain diary',route:'painDiary',duration:10},
    stretch:{label:'Take a pause',icon:'exercise',title:'Let your shoulders soften.',copy:'Your companion stretches slowly. Join in only if it feels right.',next:'Back to my day',route:'home',duration:12},
    rest:{label:'Wind down',icon:'sleep',title:'You can slow down here.',copy:'A quieter moment, with a reminder you can set on your own terms.',next:'Open reminders',route:'reminders',duration:10},
    feed:{label:'A little treat',icon:'feed',title:'A little treat, a little joy.',copy:'A tiny happy nod for a small moment together.',next:'',route:'',duration:7},
    cuddle:{label:'A gentle cuddle',icon:'cuddle',title:'A little closer. A little calmer.',copy:'A soft lean, paws together, and a moment of company.',next:'',route:'',duration:7},
    celebrate:{label:'Check-in complete',icon:'success',title:'You made a little space for yourself.',copy:'A small wave for a small act of care.',next:'',route:'',duration:4}
  };
  const PRESETS={body:{stiffness:155,damping:19,mass:1},head:{stiffness:120,damping:15,mass:.9},limb:{stiffness:190,damping:18,mass:.65},soft:{stiffness:90,damping:11,mass:.55},fluid:{stiffness:70,damping:9,mass:.45}};
  const BASE={rootX:0,rootY:0,rootR:0,rootS:1,bodyS:1,headR:0,headY:0,earL:0,earR:0,armL:0,armR:0,handL:0,handR:0,footL:0,footR:0,footLY:0,footRY:0,tailR:0,scarfR:0,gazeX:0,gazeY:0,eye:1,mouth:1,propR:0,liquidR:0};
  const actors=new Map(),templates=[],dirty=new Set();let definitions=[],sequence=0,lastFrame=0,raf=0;
  const on=()=>window.CycleCarePets?.enabled()??!matchMedia('(prefers-reduced-motion:reduce)').matches;
  const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
  const svgNode=(tag,attributes={})=>{const n=document.createElementNS(NS,tag);for(const [k,v]of Object.entries(attributes))n.setAttribute(k,v);return n;};
  const propMarkup={
    water:`<path d="M-18-30H14L10 14Q-2 20-14 14Z" fill="#f8f9f3" stroke="#779b9d" stroke-width="1.6"/><path d="M14-21C34-24 34 3 12 1" fill="none" stroke="#779b9d" stroke-width="4"/><g data-liquid><path d="M-15-12Q-2-9 12-12L9 12Q-2 17-12 12Z" fill="#9dc5c4" opacity=".8"/><path d="M-15-12Q-2-9 12-12" fill="none" stroke="#719f9e" stroke-width="1"/></g><path d="M-10-24-8 7" stroke="white" stroke-width="2" stroke-linecap="round" opacity=".8"/>`,
    notebook:`<rect x="-2" y="-48" width="63" height="76" rx="6" fill="#d8c1a5" stroke="#a98c6e" stroke-width="1.3"/><rect x="3" y="-42" width="53" height="63" rx="2" fill="#fffaf0"/><rect x="16" y="-52" width="25" height="9" rx="3" fill="#9c8980"/><path d="M12-25H45M12-13H42M12-1H46M12 11H35" stroke="#d9ccbf" stroke-width="2" stroke-linecap="round"/><path d="m10-24 3 3 5-6" fill="none" stroke="#8eaa89" stroke-width="1.7"/>`,
    pencil:`<path d="m0-4-35 26-6 1 3-6L-3-8Z" fill="#c89b62" stroke="#9d764c" stroke-width=".8"/><path d="m-35 22-6 1 3-6" fill="#75625b"/><path d="m-3-8 3 4" stroke="#d6b7b0" stroke-width="5"/>`,
    pack:`<rect x="-53" y="-23" width="106" height="48" rx="15" fill="#c7aaae" stroke="#ab8995" stroke-width="1.2"/><path d="M-43-16H43M-43 18H43" stroke="#e1cbd0" stroke-width="1.5" stroke-dasharray="2 3"/><path d="M-32-13v26M-16-13v26M0-13v26M16-13v26M32-13v26" stroke="#b897a1" stroke-width="1" opacity=".65"/>`,
    cookie:`<path d="M-11-12Q-4-19 4-13Q10-17 15-9Q12-3 17 2Q14 12 6 13Q0 19-7 12Q-16 14-16 5Q-22-4-11-12Z" fill="#d8b37b" stroke="#b28b58" stroke-width="1"/><circle cx="-5" cy="-6" r="2" fill="#94704f"/><circle cx="7" cy="-2" r="1.8" fill="#94704f"/><circle cx="0" cy="8" r="2" fill="#94704f"/>`,
    blanket:`<path d="M-66 19Q-46-20-18-12Q11-24 31-10Q62-15 70 19L58 44H-57Z" fill="#a9b9af" stroke="#879d91" stroke-width="1"/><path d="M-43 4q15-12 29-6M8-3q18-8 36 4M-52 22q55-12 105 0" fill="none" stroke="#cbd5c9" stroke-width="2"/>`
  };
  class Actor{
    constructor(svg,def){
      this.svg=svg;this.def=def;this.id=++sequence;this.action='idle';this.elapsed=0;this.clock=this.id*1.37;this.visible=true;this.gaze={x:0,y:0};this.drag=null;this.channels={};this.props={};
      this.parts=Object.fromEntries([...svg.querySelectorAll('[data-part]')].map(n=>[n.dataset.part,n]));
      for(const [name,value]of Object.entries(BASE)){
        const preset=/ear|tail|scarf/.test(name)?PRESETS.soft:/arm|hand|foot/.test(name)?PRESETS.limb:/liquid/.test(name)?PRESETS.fluid:/head|gaze/.test(name)?PRESETS.head:PRESETS.body;
        const channel=M.springValue(value,preset);channel.on('change',()=>{dirty.add(this);wake();});this.channels[name]=channel;
      }
      const l=def.joints['hand-left'],r=def.joints['hand-right'];this.clay=def.artwork==='original-clay-textures';
      this.addProp('water',this.parts['hand-right'],this.clay?r[0]-8:184,this.clay?r[1]+8:264);
      this.addProp('notebook',this.parts['hand-left'],this.clay?l[0]-8:116,this.clay?l[1]-12:244);
      this.addProp('pencil',this.parts['hand-right'],r[0],r[1]);
      this.addProp('cookie',this.parts['hand-right'],this.clay?r[0]-9:195,this.clay?r[1]+10:266);
      this.addProp('pack',this.parts.root,160,this.clay?(l[1]+r[1])/2-4:250,true);
      this.addProp('blanket',this.parts.root,160,this.clay?282:265,true);
      this.rootOrder=[...this.parts.root.children];
      this.svg.dataset.supportState='idle';this.svg.dataset.motionEngine='motion-spring';
      const stage=svg.closest('.support-stage');if(stage){stage.dataset.supportState='idle';stage.querySelector('[data-support-status]')?.setAttribute('aria-live','polite');}
      this.natural=stage?window.CycleCareNatural?.create(svg,def,this):null;
      this.staticOriginal=!!stage&&!this.natural;
      actors.set(svg,this);visibility.observe(svg);dirty.add(this);if(svg.closest('.phone')?.dataset.screen==='success')this.act('celebrate');else if(svg.closest('.support-stage')&&ACTIONS[params.get('activity')])this.act(params.get('activity'));wake();
    }
    addProp(name,parent,x,y,behind=false){
      const group=svgNode('g',{'data-support-prop':name,'aria-hidden':'true',opacity:'0'}),position=svgNode('g',{transform:`translate(${x} ${y})`});
      position.innerHTML=propMarkup[name];group.append(position);
      if(behind){const firstArm=parent.querySelector(':scope>[data-part="arm-left"]');parent.insertBefore(group,firstArm||parent.lastElementChild);}else parent.insertBefore(group,parent.firstChild);
      const alpha=M.springValue(0,{stiffness:220,damping:28,mass:.5});alpha.on('change',()=>{group.style.opacity=clamp(alpha.get(),0,1);});if(name==='pencil')position.setAttribute('transform','translate(204 256) rotate(-80) scale(.65)');this.props[name]={group,position,alpha,x,y};
    }
    act(action){
      if(!ACTIONS[action])return;this.action=action;this.elapsed=0;this.svg.dataset.supportState=action;
      this.natural?.play(action);
      for(const child of this.rootOrder)this.parts.root.append(child);
      if(['water','checkin','stretch','feed'].includes(action))this.parts.root.append(this.parts['arm-right']);
      if(['water','checkin','stretch'].includes(action))this.parts.root.append(this.parts['arm-left']);
      if(action==='checkin')this.parts.root.append(this.parts['arm-right']);
      const stage=this.svg.closest('.support-stage');if(stage)stage.dataset.supportState=action;
      this.updateCopy(true);this.sample(0);dirty.add(this);wake();
    }
    updateCopy(force=false){
      const stage=this.svg.closest('.support-stage');if(!stage)return;
      const a=ACTIONS[this.action],breathe=this.action==='breathe',inhaling=(this.elapsed%10)<4;
      const complete=breathe&&this.elapsed>=a.duration;const label=complete?'Breathing pause complete':breathe?(inhaling?'Breathe in':'Breathe out'):a.label;
      const status=stage.querySelector('[data-support-status]');if(status&&status.textContent!==label)status.textContent=label;
      const scope=stage.closest('.support-pet-page')||stage.closest('.support-lab-card');if(!scope)return;
      if(force){
        const title=scope.querySelector('[data-support-title]'),copy=scope.querySelector('[data-support-copy]'),next=scope.querySelector('[data-support-next]');
        if(title)title.textContent=a.title;if(copy)copy.textContent=a.copy;
        if(next){next.hidden=!a.next;next.textContent=a.next;next.dataset.supportNext=this.action;}
        scope.querySelectorAll('[data-support-action]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.supportAction===this.action)));
      }
      const progress=scope.querySelector('[data-support-time]');
      if(progress){const remaining=Math.max(0,Math.ceil((a.duration||0)-this.elapsed));progress.textContent=breathe?`${remaining}s · follow your own pace`:this.action==='idle'?'Ready when you are':'A little moment of care';}
    }
    sample(dt){
      this.clock+=dt;const enabled=on()&&!document.hidden;this.elapsed+=dt;
      if(this.staticOriginal){this.updateCopy();dirty.add(this);return;}
      if(this.natural){
        this.natural.step(dt,enabled);
        const halo=this.svg.closest('.support-stage')?.querySelector('.support-breath-halo');
        if(halo){const beat=this.elapsed%10,amount=beat<4?(1-Math.cos(beat/4*Math.PI))/2:(1+Math.cos((beat-4)/6*Math.PI))/2;halo.style.opacity=this.action==='breathe'&&this.elapsed<30?.15+amount*.16:0;halo.style.transform=enabled?`scale(${.9+amount*.17})`:'scale(1)';}
        if(['feed','cuddle','celebrate'].includes(this.action)&&this.elapsed>=ACTIONS[this.action].duration){this.act('idle');return;}
        if(Math.floor(this.elapsed*4)!==this.lastLabel){this.lastLabel=Math.floor(this.elapsed*4);this.updateCopy();}
        return;
      }
      const t=this.elapsed,c=this.clock,p={...BASE},a=this.action;
      // Grounded torso and planted feet; the artboard itself never bobs.
      p.bodyS=1+Math.sin(c*1.7)*.006;p.headR=Math.sin(c*.64)*1.1;p.tailR=Math.sin(c*1.3)*(this.def.species==='bunny'?2:5);p.gazeX=this.gaze.x;p.gazeY=this.gaze.y;
      const blink=c%5.6;p.eye=blink<.18?1-Math.sin(blink/.18*Math.PI)*.97:1;
      const props=[];const breathHalo=this.svg.closest('.support-stage')?.querySelector('.support-breath-halo');if(breathHalo&&a!=='breathe')breathHalo.style.opacity=0;
      if(a==='breathe'){
        const beat=t>=30?10:t%10,amount=beat<4?(1-Math.cos(beat/4*Math.PI))/2:(1+Math.cos((beat-4)/6*Math.PI))/2;
        p.bodyS=1+amount*.055;p.headY=-amount*2;p.armL=-34-amount*4;p.armR=34+amount*4;p.eye=.08;p.headR=-2;
        const halo=this.svg.closest('.support-stage')?.querySelector('.support-breath-halo');if(halo){halo.style.transform=enabled?`scale(${.88+amount*.22})`:'scale(1)';halo.style.opacity=.16+amount*.2;}
      }else if(a==='water'){
        const reach=clamp(t/1.1,0,1);p.armR=20*reach;p.armL=-55*reach;p.handR=-4;p.headR=-5;p.gazeY=4;p.gazeX=-1;props.push('water');
      }else if(a==='checkin'){
        p.armL=-11;p.armR=69;p.handR=(t<10?Math.sin(t*5)*7:0)-8;p.headR=6;p.headY=2;p.gazeX=-2;p.gazeY=4;props.push('notebook','pencil');
      }else if(a==='comfort'){
        p.armL=-22;p.armR=22;p.headR=-6;p.eye=.6;p.bodyS=1.012;props.push('pack');
      }else if(a==='stretch'){
        const stretch=(1-Math.cos(Math.min(1,t/3)*Math.PI))/2;const settle=t>8?Math.max(0,1-(t-8)/3):1;p.armL=125*stretch*settle;p.armR=-125*stretch*settle;p.rootY=-7*stretch*settle;p.footLY=7*stretch*settle;p.footRY=7*stretch*settle;p.bodyS=1+stretch*.04*settle;p.headR=Math.sin(t*.8)*5;p.eye=.65;
      }else if(a==='rest'){
        p.headR=12;p.headY=5;p.armL=-20;p.armR=22;p.eye=.03;p.bodyS=1+Math.sin(c*.9)*.012;props.push('blanket');
      }else if(a==='feed'){
        const lift=clamp((t-.4)/1.1,0,1);p.armR=115*lift;p.handR=12;p.armL=-8;p.headR=-6;p.gazeY=2;p.mouth=t>1.6?1+Math.sin(t*12)*.22:1;p.eye=t>2?.5:1;props.push('cookie');
      }else if(a==='cuddle'){
        const settle=clamp(t/.8,0,1);p.armL=-66*settle;p.armR=66*settle;p.headR=9;p.headY=3;p.rootR=-2;p.eye=.04;p.bodyS=1.025;
      }else if(a==='celebrate'){
        p.armR=145;p.handR=Math.sin(t*7)*15;p.headR=-7;p.armL=-15;p.rootR=Math.sin(t*3)*1.7;
      }
      if(this.clay){
        p.tailR=0;p.handL=0;p.handR=0;p.footLY=0;p.footRY=0;p.rootY=0;
        p.headR=clamp(p.headR,-5,5);p.headY=clamp(p.headY,-2,2);
        if(a==='water'){p.armL=-12*clamp(t/1.1,0,1);p.armR=5*clamp(t/1.1,0,1);}
        if(a==='feed'){
          const shoulder=this.def.joints['arm-right'],hand=this.def.joints['hand-right'];
          const mouths={bunny:[163,190],cat:[157,156],bear:[157,152],fox:[147,178]},mouth=mouths[this.def.species];
          const angle=(Math.atan2(mouth[1]-shoulder[1],mouth[0]-shoulder[0])-Math.atan2(hand[1]+10-shoulder[1],hand[0]-9-shoulder[0]))*180/Math.PI;
          p.armR=((angle+540)%360-180)*clamp((t-.4)/1.1,0,1);
        }
      }
      if(this.drag){p.headR=this.drag.angle;p.headY=this.drag.y;p.eye=.45;}
      // Soft parts respond to angular/vertical velocity with independent springs.
      const headVelocity=this.channels.headR.getVelocity(),bodyVelocity=this.channels.rootY.getVelocity();
      p.earL=-p.headR*.38-clamp(headVelocity*.07+bodyVelocity*.04,-9,9);
      p.earR=-p.headR*.26-clamp(headVelocity*.09+bodyVelocity*.04,-11,11);
      p.scarfR=this.clay?0:-p.rootR*.8-clamp(this.channels.armR.getVelocity()*.025,-7,7);
      p.propR=-p.armR*.86;p.liquidR=-(p.armR+p.handR+p.propR+p.rootR)+clamp(this.channels.armR.getVelocity()*.025,-6,6);
      for(const [key,v]of Object.entries(p)){if(enabled)this.channels[key].set(v);else this.channels[key].jump(key==='eye'&&a==='idle'?1:v);}
      for(const [name,prop]of Object.entries(this.props)){const visible=props.includes(name)?1:0;if(enabled)prop.alpha.set(visible);else{prop.alpha.jump(visible);prop.group.style.opacity=visible;}}
      this.svg.dataset.supportPhase=a==='breathe'?(t%10<4?'inhale':'exhale'):a;
      if(['feed','cuddle','celebrate'].includes(a)&&ACTIONS[a].duration&&t>=ACTIONS[a].duration){this.act('idle');return;}
      if(Math.floor(t*4)!==this.lastLabel){this.lastLabel=Math.floor(t*4);this.updateCopy();}
      dirty.add(this);
    }
    render(){
      if(this.natural)return;
      if(this.staticOriginal){this.parts['original-rest'].style.display='';this.parts.root.style.visibility='hidden';return;}
      const v=Object.fromEntries(Object.entries(this.channels).map(([k,n])=>[k,n.get()]));
      if(this.parts['original-rest']){const rest=this.action==='idle';this.parts['original-rest'].style.display=rest?'':'none';this.parts.root.style.visibility=rest?'hidden':'visible';}
      const transform=(part,rotation=0,x=0,y=0,sx=1,sy=sx)=>{const node=this.parts[part];if(!node)return;const origin=this.def.joints[part]||[160,240];node.style.transformBox='view-box';node.style.transformOrigin=`${origin[0]}px ${origin[1]}px`;node.style.transform=`translate(${x}px,${y}px) rotate(${rotation}deg) scale(${sx},${sy})`;};
      transform('root',v.rootR,v.rootX,v.rootY,v.rootS);transform('body',0,0,0,1,v.bodyS);transform('head',v.headR,0,v.headY);
      transform('ear-left',this.clay?clamp(v.earL,-3,3):v.earL);transform('ear-right',this.clay?clamp(v.earR,-3,3):v.earR);transform('arm-left',v.armL);transform('arm-right',v.armR);transform('hand-left',v.handL);transform('hand-right',v.handR);
      transform('foot-left',v.footL,0,v.footLY);transform('foot-right',v.footR,0,v.footRY);transform('tail',v.tailR);transform('scarf',v.scarfR);transform('pupils',0,v.gazeX,v.gazeY);transform('eyes',0,0,0,1,Math.max(.025,v.eye));transform('mouth',0,0,0,1,v.mouth);
      if(this.parts['eye-cleanplate'])this.parts['eye-cleanplate'].style.opacity=clamp(1-v.eye,0,1);
      if(this.parts['blink-lines'])this.parts['blink-lines'].style.opacity=v.eye<.25?1:0;
      if(this.parts.shadow){const origin='160px 305px';this.parts.shadow.style.transformOrigin=origin;this.parts.shadow.style.transform=`scale(${1+v.rootY*.006},1)`;}
      const cup=this.props.water;if(cup){cup.position.setAttribute('transform',`translate(${cup.x} ${cup.y}) rotate(${v.propR})`);const liquid=cup.position.querySelector('[data-liquid]');liquid.setAttribute('transform',`rotate(${v.liquidR})`);}
      if(this.clay&&this.props.pencil){
        const rotate=(x,y,deg)=>{const rad=deg*Math.PI/180;return [x*Math.cos(rad)-y*Math.sin(rad),x*Math.sin(rad)+y*Math.cos(rad)];};
        const sl=this.def.joints['arm-left'],sr=this.def.joints['arm-right'],r=this.def.joints['hand-right'],book=this.props.notebook;
        const a=rotate(book.x+29-sl[0],book.y-10-sl[1],v.armL),b=rotate(r[0]-sr[0],r[1]-sr[1],v.armR);
        const direction=Math.atan2(sl[1]+a[1]-sr[1]-b[1],sl[0]+a[0]-sr[0]-b[0])*180/Math.PI;
        this.props.pencil.position.setAttribute('transform',`translate(${r[0]} ${r[1]}) rotate(${direction-150.7-v.armR-v.handR}) scale(.85)`);
      }
      this.svg.dataset.poseHead=v.headR.toFixed(2);this.svg.dataset.poseArm=v.armR.toFixed(2);
    }
    pause(){this.natural?.pause();for(const n of Object.values(this.channels))n.stop();for(const p of Object.values(this.props))p.alpha.stop();}
    destroy(){this.natural?.dispose();visibility.unobserve(this.svg);for(const n of Object.values(this.channels))n.destroy();for(const p of Object.values(this.props))p.alpha.destroy();actors.delete(this.svg);dirty.delete(this);}
  }
  const visibility=new IntersectionObserver(entries=>{for(const e of entries){const actor=actors.get(e.target);if(actor){actor.visible=e.isIntersecting;if(!actor.visible)actor.pause();else wake();}}},{threshold:0});
  function tick(now){
    raf=0;const dt=lastFrame?Math.min((now-lastFrame)/1000,.04):0;lastFrame=now;let keep=false;
    for(const actor of actors.values()){
      if(!actor.svg.isConnected){actor.destroy();continue;}
      if(!actor.visible||document.hidden)continue;
      if(on()){actor.sample(dt);keep=true;}else if(dirty.has(actor)){actor.sample(0);actor.pause();}
    }
    for(const actor of dirty){if(actor.svg.isConnected&&actor.visible)actor.render();}dirty.clear();
    if(keep)raf=requestAnimationFrame(tick);else lastFrame=0;
  }
  function wake(){if(!raf&&!document.hidden)raf=requestAnimationFrame(tick);}
  function instantiate(image){
    const index=+image.dataset.companion||0,def=definitions[index],source=templates[index];if(!def||!source)return;
    const svg=source.cloneNode(true),token=++sequence;const ids=new Map();
    svg.querySelectorAll('[id]').forEach(n=>{const old=n.id;ids.set(old,`${old}-${token}`);n.id=ids.get(old);});
    for(const node of [svg,...svg.querySelectorAll('*')])for(const attribute of [...node.attributes]){
      let text=attribute.value;for(const [old,next]of ids)text=text.replaceAll(`url(#${old})`,`url(#${next})`).replace(new RegExp(`^${old}$`),next);if(text!==attribute.value)node.setAttribute(attribute.name,text);
    }
    svg.setAttribute('class',image.getAttribute('class')+' rig-character');svg.dataset.companion=index;svg.setAttribute('data-pet-art','');svg.setAttribute('aria-label',`${def.name}, your ${def.species} companion`);
    image.replaceWith(svg);new Actor(svg,def);
  }
  function upgrade(){for(const actor of actors.values())if(!actor.svg.isConnected)actor.destroy();document.querySelectorAll('img[data-pet-art]').forEach(instantiate);}
  const readout=()=>`<div class="support-readout"><h2 data-support-title>${ACTIONS.idle.title}</h2><p data-support-copy>${ACTIONS.idle.copy}</p><div class="support-next-row"><button class="primary" data-support-next hidden></button><button class="text-button" data-support-stop>Resting pose</button></div></div>`;
  const stage=(index=state.pet)=>`<section class="habitat support-stage" aria-label="Animated companion"><div class="support-stage-top"><span class="badge sage" data-support-status aria-live="polite">Here with you</span><button class="motion-control" data-motion-toggle>Play motion</button></div><div class="support-breath-halo" aria-hidden="true"></div>${petImg(index,'pet-main')}<span class="support-time" data-support-time>Ready when you are</span></section>`;
  const useful=()=>`<div class="support-actions">${['breathe','water','checkin','comfort','stretch','rest'].map(name=>`<button data-support-action="${name}" aria-pressed="false"><span class="support-action-icon">${icon(ACTIONS[name].icon)}</span><span>${ACTIONS[name].label}</span>${icon('forward')}</button>`).join('')}</div>`;
  const beforePet=SCREENS.pet;
  SCREENS.pet=()=>{
    const t=document.createElement('template');t.innerHTML=beforePet();
    t.content.querySelector('.habitat').outerHTML=stage();t.content.querySelector('.pet-thought').outerHTML=readout()+`<div class="section-label"><h3>A little help for you</h3></div>`+useful();
    const actions=t.content.querySelector('.pet-actions');actions.insertAdjacentHTML('beforebegin','<div class="section-label"><h3>A little care for your companion</h3></div>');
    const oldWater=t.content.querySelector('[data-care="water"]');if(oldWater)oldWater.textContent='Bring a glass';
    return `<div class="support-pet-page">${t.innerHTML}</div>`;
  };
  const previousRender=render;
  render=function(){
    if(params.get('board')==='pet-motion'){
      document.querySelector('#app').innerHTML=galleryHeader('pets')+`<section class="support-lab-intro"><div><span class="overline">COMPANION MOTION STUDY</span><h1>Small help. Real character.</h1><p>Original soft-clay artwork, with moving paws, helpful gestures and spring follow-through.</p></div><button class="motion-control" data-motion-toggle>Play motion</button></section><div class="support-lab-actions">${Object.keys(ACTIONS).filter(x=>x!=='celebrate').map(name=>`<button data-support-all="${name}">${icon(ACTIONS[name].icon)}${name==='idle'?'Resting pose':ACTIONS[name].label}</button>`).join('')}</div><section class="support-lab-grid">${PETS.map((pet,index)=>`<article class="support-lab-card"><div class="support-lab-name"><h2>${pet[1]}</h2><a href="assets/pets/${pet[0]}.png" download>Original art ↗</a></div>${stage(index)}${readout()}</article>`).join('')}</section>`;
      document.documentElement.dataset.ready='true';
    }else previousRender();
    const tabs=document.querySelector('.gallery-tabs');if(tabs&&!tabs.querySelector('[href="?board=pet-motion&motion=on"]'))tabs.insertAdjacentHTML('beforeend','<a href="?board=pet-motion&motion=on">Pet motion study</a>');
    upgrade();
  };
  function actorFor(node){const scope=node.closest('.phone,.support-lab-card');return scope?actors.get(scope.querySelector('svg.rig-character')):null;}
  function revealStage(actor){const stage=actor?.svg.closest('.support-stage'),frame=stage?.closest('.content');if(!stage||!frame)return;const a=stage.getBoundingClientRect(),b=frame.getBoundingClientRect();if(a.top<b.top||a.bottom>b.bottom)stage.scrollIntoView({block:'center',behavior:on()?'smooth':'instant'});}
  document.addEventListener('click',event=>{
    const action=event.target.closest('[data-support-action]');if(action){const actor=actorFor(action);actor?.act(action.dataset.supportAction);revealStage(actor);}
    const all=event.target.closest('[data-support-all]');if(all)for(const actor of actors.values())if(actor.svg.closest('.support-lab-card'))actor.act(all.dataset.supportAll);
    const stop=event.target.closest('[data-support-stop]');if(stop)actorFor(stop)?.act('idle');
    const next=event.target.closest('[data-support-next]');if(next){const actor=actorFor(next),name=next.dataset.supportNext;if(name==='breathe')actor?.act('idle');else if(next.closest('.phone')){if(name==='water'&&typeof logReviewState!=='undefined')logReviewState.expanded.add('rest');navigate(next,ACTIONS[name]?.route||'home');}}
  });
  // Replace legacy whole-image feed/cuddle feedback with the actual articulated action.
  document.addEventListener('click',event=>{const button=event.target.closest('[data-care]');if(button&&actorFor(button)){event.preventDefault();event.stopImmediatePropagation();const actor=actorFor(button);actor.act(button.dataset.care);revealStage(actor);}},true);
  document.addEventListener('pointermove',event=>{
    if(!matchMedia('(hover:hover) and (pointer:fine)').matches)return;
    const svg=event.target.closest('svg.rig-character');if(!svg)return;const actor=actors.get(svg),box=svg.getBoundingClientRect();if(actor){actor.gaze={x:clamp((event.clientX-box.left-box.width/2)/box.width*8,-3,3),y:clamp((event.clientY-box.top-box.height*.45)/box.height*5,-2,3)};}
  });
  document.addEventListener('pointerdown',event=>{const svg=event.target.closest('.support-stage svg.rig-character');if(!svg||!on())return;const actor=actors.get(svg);if(!actor)return;const box=svg.getBoundingClientRect();if(event.clientY>box.top+box.height*.65)return;svg.setPointerCapture(event.pointerId);actor.act('cuddle');actor.drag={startX:event.clientX,startY:event.clientY,angle:0,y:0};});
  document.addEventListener('pointermove',event=>{const svg=event.target.closest('svg.rig-character'),actor=actors.get(svg);if(actor?.drag){actor.drag.angle=clamp((event.clientX-actor.drag.startX)*.15,-12,12);actor.drag.y=clamp((event.clientY-actor.drag.startY)*.1,-4,5);}});
  for(const name of ['pointerup','pointercancel'])document.addEventListener(name,event=>{const svg=event.target.closest('svg.rig-character'),actor=actors.get(svg);if(actor?.drag)actor.drag=null;});
  new MutationObserver(()=>{if(templates.length)upgrade();}).observe(document.querySelector('#app'),{childList:true,subtree:true});
  new MutationObserver(()=>{for(const actor of actors.values()){actor.pause();dirty.add(actor);}wake();}).observe(document.documentElement,{attributes:true,attributeFilter:['data-motion']});
  document.addEventListener('visibilitychange',()=>{if(document.hidden){for(const actor of actors.values())actor.pause();if(raf)cancelAnimationFrame(raf);raf=0;lastFrame=0;}else wake();});
  window.petRigReady=fetch('assets/pets/textured-rigs/rig-manifest.json').then(r=>r.json()).then(async defs=>{
    definitions=defs;const sources=await Promise.all(defs.map(d=>fetch('assets/pets/textured-rigs/'+d.file).then(r=>r.text())));
    const preload=[];
    sources.forEach((text,index)=>{
      const svg=new DOMParser().parseFromString(text,'image/svg+xml').documentElement;
      const base=new URL('assets/pets/textured-rigs/'+defs[index].file,location.href);
      svg.querySelectorAll('image').forEach(image=>image.setAttribute('href',new URL(image.getAttribute('href'),base).href));
      templates.push(svg);
    });
    for(const def of defs)for(const path of [def.source_png,def.cleanplate,def.limb_texture].filter(Boolean))preload.push(new Promise(resolve=>{const image=new Image();image.onload=resolve;image.onerror=resolve;image.src=path;}));
    await Promise.all(preload);upgrade();document.documentElement.dataset.petRigsReady='true';return true;
  });
  if(window.CycleCarePets){const oldReact=window.CycleCarePets.react;window.CycleCarePets.react=(node,action)=>{const svg=node?.matches('svg.rig-character')?node:node?.querySelector('svg.rig-character');const actor=actors.get(svg);if(actor)actor.act(action||'cuddle');else oldReact(node,action);};}
  window.CycleCareSupport={actions:ACTIONS,actors,play:(name)=>{for(const actor of actors.values())if(actor.visible)actor.act(name);},debug:()=>[...actors.values()].map(a=>({name:a.def.name,action:a.action,visible:a.visible,head:a.channels.headR.get(),arm:a.channels.armR.get(),headVelocity:a.channels.headR.getVelocity(),ear:a.channels.earL.get(),engine:'Motion 14.9.0 springValue'}))};
})();
