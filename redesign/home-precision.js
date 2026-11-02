/* Design prototype: fictional cycle dates and source-informed illustrative curves. */
(()=>{
  const baseHome=SCREENS.home;
  const phaseFor=d=>d<=5?'menstrual':d<=14?'follicular':d===15?'ovulation':'luteal';
  const phases={
    menstrual:{name:'Menstrual',start:1,end:5,color:'var(--rose)',copy:'The period at the start of this example cycle.'},
    follicular:{name:'Follicular',start:6,end:14,color:'var(--sage)',copy:'Estrogen generally rises as a dominant follicle develops.'},
    ovulation:{name:'Ovulation',start:15,end:15,color:'var(--violet)',copy:'The short LH surge is associated with ovulation. Timing varies.'},
    luteal:{name:'Luteal',start:16,end:28,color:'var(--plum)',copy:'Progesterone generally rises after ovulation and falls before the next period.'}
  };
  const date=d=>new Date(2026,9,7+d).toLocaleDateString('en-US',{month:'short',day:'numeric'});
  const profiles=[
    {key:'estrogen',name:'Estrogen',short:'E2',color:'var(--h-estrogen)',points:[[1,.12],[4,.10],[7,.24],[10,.49],[12.5,.9],[14,.63],[16,.26],[19,.38],[21,.47],[24,.35],[26,.16],[28,.10]],copy:'A larger rise before ovulation and a smaller rise during the luteal phase.'},
    {key:'progesterone',name:'Progesterone',short:'P4',color:'var(--h-progesterone)',points:[[1,.055],[8,.05],[12,.055],[14,.075],[15,.13],[17,.4],[20,.8],[22,.9],[24,.73],[26,.37],[28,.075]],copy:'Usually low before ovulation, then higher during the luteal phase.'},
    {key:'lh',name:'LH',short:'LH',color:'var(--h-lh)',points:[[1,.09],[7,.10],[11,.12],[12.5,.15],[13.3,.3],[14.2,.94],[15,.5],[15.8,.18],[17,.095],[23,.08],[28,.09]],copy:'A short, distinct surge around ovulation, rather than a sustained rise.'},
    {key:'fsh',name:'FSH',short:'FSH',color:'var(--h-fsh)',points:[[1,.26],[3,.32],[6,.22],[9,.15],[12,.20],[14,.40],[15.5,.29],[18,.16],[22,.12],[26,.17],[28,.24]],copy:'Supports follicle development, with a smaller rise around ovulation.'}
  ];
  // Shape-preserving cubic Hermite interpolation: no wavy, overshooting peaks.
  profiles.forEach(h=>{
    const p=h.points,n=p.length,dx=[],s=[];
    for(let i=0;i<n-1;i++){dx[i]=p[i+1][0]-p[i][0];s[i]=(p[i+1][1]-p[i][1])/dx[i];}
    h.tangents=p.map((_,i)=>{
      if(i===0)return s[0];if(i===n-1)return s[n-2];
      if(s[i-1]*s[i]<=0)return 0;
      const a=2*dx[i]+dx[i-1],b=dx[i]+2*dx[i-1];return (a+b)/(a/s[i-1]+b/s[i]);
    });
  });
  function value(h,d){
    const p=h.points;let i=0;while(i<p.length-2&&d>p[i+1][0])i++;
    const width=p[i+1][0]-p[i][0],t=Math.max(0,Math.min(1,(d-p[i][0])/width));
    return (2*t*t*t-3*t*t+1)*p[i][1]+(t*t*t-2*t*t+t)*width*h.tangents[i]+(-2*t*t*t+3*t*t)*p[i+1][1]+(t*t*t-t*t)*width*h.tangents[i+1];
  }
  const stateOf=home=>({day:+home.dataset.exploredDay||23,focus:home.dataset.hormoneFocus||'all',zoom:home.dataset.chartRange||'cycle',expanded:home.dataset.chartExpanded==='true'});
  const bounds=s=>s.zoom==='phase'?[Math.max(1,phases[phaseFor(s.day)].start-1),Math.min(28,phases[phaseFor(s.day)].end+1)]:[1,28];
  const metrics=s=>{const [from,to]=bounds(s);return {from,to,top:30,bottom:s.expanded?270:185,x:d=>35+(d-from)/(to-from)*280,y:v=>(s.expanded?270:185)-v*(s.expanded?235:150)};};
  function pathFor(h,s){
    const m=metrics(s),xs=[m.from,...h.points.map(p=>p[0]).filter(x=>x>m.from&&x<m.to),m.to];
    let path=`M${m.x(xs[0])},${m.y(value(h,xs[0]))}`;
    for(let i=1;i<xs.length;i++){
      const a=xs[i-1],b=xs[i],width=b-a;
      const deriv=d=>(value(h,Math.min(28,d+.001))-value(h,Math.max(1,d-.001)))/(Math.min(28,d+.001)-Math.max(1,d-.001));
      path+=`C${m.x(a+width/3)},${m.y(value(h,a)+deriv(a)*width/3)} ${m.x(b-width/3)},${m.y(value(h,b)-deriv(b)*width/3)} ${m.x(b)},${m.y(value(h,b))}`;
    }
    return path;
  }
  function trend(h,d){
    const v=value(h,d),delta=value(h,Math.min(28,d+.35))-value(h,Math.max(1,d-.35));
    return {level:v<.22?'Lower':v<.6?'Moderate':'Higher',direction:Math.abs(delta)<.016?'Steady':delta>0?'Rising':'Falling',arrow:Math.abs(delta)<.016?'→':delta>0?'↗':'↘'};
  }
  function plot(s){
    const m=metrics(s),focused=profiles.find(h=>h.key===s.focus), ticks=s.zoom==='cycle'?[1,7,14,21,28]:Array.from(new Set([m.from,Math.round((m.from+m.to)/2),m.to]));
    const band=(from,to,color)=>{const a=Math.max(m.from,from),b=Math.min(m.to,to);return b>a?`<rect x="${m.x(a)}" y="${m.top}" width="${m.x(b)-m.x(a)}" height="${m.bottom-m.top}" fill="${color}" opacity=".055"/>`:'';};
    return `<svg class="hormone-chart precision-chart" viewBox="0 0 336 ${m.bottom+45}" aria-hidden="true"><defs>${profiles.map(h=>`<linearGradient id="wash-${h.key}" x1="0" x2="0" y1="0" y2="1"><stop stop-color="${h.color}" stop-opacity=".21"/><stop offset="1" stop-color="${h.color}" stop-opacity=".01"/></linearGradient>`).join('')}</defs>${band(1,5.5,'var(--rose)')}${band(5.5,14.5,'var(--sage)')}${band(14.5,15.5,'var(--violet)')}${band(15.5,28,'var(--plum)')}${[0,.5,1].map(v=>`<path class="precision-grid" d="M35 ${m.y(v)}H315"/><text class="precision-y" x="27" y="${m.y(v)+3}" text-anchor="end">${v===0?'Low':v===1?'High':'Mid'}</text>`).join('')}${focused?`<path class="hormone-area" fill="url(#wash-${focused.key})" d="${pathFor(focused,s)}L315 ${m.bottom}H35Z"/>`:''}${profiles.map(h=>`<path class="hormone-curve ${s.focus!=='all'&&s.focus!==h.key?'is-muted':''}" data-hormone-curve="${h.key}" d="${pathFor(h,s)}" style="stroke:${h.color}"/>`).join('')}<g data-hormone-cursor class="hormone-cursor" style="transform:translateX(${m.x(s.day)}px)"><path d="M0 ${m.top-5}V${m.bottom}"/>${profiles.map(h=>`<circle data-hormone-dot="${h.key}" class="${s.focus!=='all'&&s.focus!==h.key?'is-muted':''}" cy="${m.y(value(h,s.day))}" r="3.7" style="fill:${h.color}"/>`).join('')}</g>${ticks.map(d=>`<text x="${m.x(d)}" y="${m.bottom+18}" text-anchor="middle" class="precision-tick">${d}</text><text x="${m.x(d)}" y="${m.bottom+33}" text-anchor="middle" class="precision-date">${date(d)}</text>`).join('')}</svg>`;
  }
  const phaseArcs=[['menstrual',1,5],['follicular',6,14],['ovulation',15,15],['luteal',16,28]];
  function arc(from,to){const a=(from-1)/28*Math.PI*2-Math.PI/2+.025,b=to/28*Math.PI*2-Math.PI/2-.025;return `M${160+126*Math.cos(a)},${160+126*Math.sin(a)}A126 126 0 ${b-a>Math.PI?1:0} 1 ${160+126*Math.cos(b)},${160+126*Math.sin(b)}`;}
  const ring=()=>`<section class="home-orbit-card precision-cycle"><header class="precision-cycle-heading"><div><span class="orbit-eyebrow">OCT 8 — NOV 4</span><h2>Your cycle</h2></div><span class="precision-status">Day 23 of 28</span></header><div class="cycle-wheel"><svg class="cycle-dial" data-cycle-dial viewBox="0 0 320 320" role="slider" tabindex="0" aria-label="Explore cycle day" aria-valuemin="1" aria-valuemax="28" aria-valuenow="23" aria-valuetext="Day 23, Oct 30, luteal phase"><circle class="orbit-base" cx="160" cy="160" r="126"/>${phaseArcs.map(([p,a,b])=>`<path class="orbit-phase ${p}" d="${arc(a,b)}"/>`).join('')}${Array.from({length:28},(_,i)=>{const a=(i+.5)/28*Math.PI*2-Math.PI/2;const major=i%7===0;return `<path class="precision-ring-tick" d="M${160+143*Math.cos(a)},${160+143*Math.sin(a)}L${160+(major?150:146)*Math.cos(a)},${160+(major?150:146)*Math.sin(a)}"/>`;}).join('')}<circle cx="160" cy="160" r="109" class="precision-inner-ring"/><g class="orbit-cursor" data-orbit-cursor data-angle="${22.5/28*360}" style="transform:rotate(${22.5/28*360}deg)"><g transform="translate(160 34)"><circle r="9"/><circle r="3.5"/></g></g></svg><div class="orbit-center precision-orbit-center"><span class="precision-center-label" data-orbit-label>Period in about</span><strong data-orbit-metric>6<span>days</span></strong><span class="precision-center-date" data-orbit-date>Estimated · Nov 5</span><span class="precision-phase-pill" data-orbit-phase>Luteal phase</span><small data-orbit-day>Cycle day 23 · Today</small></div></div><div class="precision-ring-controls"><span>Drag the ring to explore</span><button data-orbit-today>Today ${icon('undo')}</button></div><input class="precision-cycle-range" data-cycle-range type="range" min="1" max="28" value="23" aria-label="Explore cycle day"><div class="orbit-forecast precision-forecast"><span>${icon('calendar')}<span>Next period estimate<strong>November 5–9</strong></span></span><button data-home-confidence aria-label="About this estimate">${icon('help')}</button></div><div class="home-hero-actions"><button class="primary" data-go="log">${icon('plus')}Log today</button><button class="home-period-action" data-go="periodEdit">${icon('period')}Log period</button></div></section>`;
  const readouts=s=>profiles.map(h=>{const t=trend(h,s.day);return `<button class="hormone-reading ${s.focus===h.key?'selected':''}" data-hormone="${h.key}" style="--reading-color:${h.color}" aria-pressed="${s.focus===h.key}"><span><i></i>${h.name}</span><strong>${t.arrow} ${t.direction}</strong><small>${t.level} in the illustration</small></button>`;}).join('');
  const chart=()=>{const s={day:23,focus:'all',zoom:'cycle',expanded:false};return `<section class="hormone-card precision-hormones" aria-label="Interactive educational hormone chart"><header class="precision-chart-header"><div><span class="orbit-eyebrow">UNDERSTAND YOUR CYCLE</span><h2>Hormone patterns</h2></div><button data-chart-expand aria-label="Expand hormone chart" aria-expanded="false">${icon('external')}</button></header><p class="precision-chart-subtitle">An illustrative cycle. Explore what changes.</p><div class="precision-chart-toolbar"><div class="precision-view-toggle" role="group" aria-label="Chart time range"><button data-chart-zoom="cycle" aria-pressed="true">Full cycle</button><button data-chart-zoom="phase" aria-pressed="false">This phase</button></div><button class="precision-all" data-hormone="all" aria-pressed="true">All hormones</button></div><div class="precision-chart-meta"><span>Relative pattern · each curve normalized</span><span>Cycle day</span></div><div class="precision-chart-stage" data-hormone-plot role="slider" tabindex="0" aria-label="Scrub hormone patterns by cycle day" aria-valuemin="1" aria-valuemax="28" aria-valuenow="23" aria-valuetext="Day 23, Oct 30, luteal phase"><div class="precision-plot-content">${plot(s)}</div><div class="precision-chart-tooltip" data-chart-tooltip>Oct 30 <strong>Day 23</strong></div></div><div class="precision-selected-day"><strong data-hormone-day>Day 23 · Luteal</strong><button data-chart-today>Today ${icon('undo')}</button></div><input data-hormone-range type="range" min="1" max="28" value="23" aria-label="Explore hormone pattern by cycle day"><div class="precision-readings" data-hormone-readings>${readouts(s)}</div><div class="precision-pattern-note"><span class="precision-phase-dot"></span><div><strong data-pattern-title>Luteal phase</strong><p data-hormone-explanation>${phases.luteal.copy}</p></div></div><p class="precision-chart-hint">Drag the chart to explore. Tap a hormone to focus.</p><div class="hormone-footnote">${icon('info')}<span>Educational illustration, not your measured hormone levels. <a href="https://crh.ucsf.edu/about-fertility/normal-menstrual-cycle" target="_blank" rel="noopener">About these patterns</a></span></div></section>`;};
  SCREENS.home=()=>{
    const t=document.createElement('template');t.innerHTML=baseHome();
    const home=t.content.querySelector('.home-refined');home.classList.add('home-orbit','home-precision');
    home.dataset.exploredDay='23';home.dataset.hormoneFocus='all';home.dataset.chartRange='cycle';
    t.content.querySelector('.home-status-hero').outerHTML=ring();
    t.content.querySelector('.greeting h1').textContent='Your day, at a glance.';
    t.content.querySelector('.home-reference-stats').insertAdjacentHTML('afterend',chart());
    const confidence=t.content.querySelector('.home-confidence-note');t.content.querySelector('.home-orbit-card').after(confidence);
    const companion=t.content.querySelector('.home-companion-link');
    const separate=document.createElement('section');separate.className='precision-companion';separate.setAttribute('aria-label','Your companion');
    separate.innerHTML=`<button class="pet-hello" data-pet-hello aria-label="Say hello to ${PETS[state.pet][1]}">${petImg(state.pet,'home-hero-pet')}</button><div><strong>A little company.</strong><button data-go="pet">Visit ${PETS[state.pet][1]} ${icon('forward')}</button></div><button class="motion-control" data-motion-toggle>Play motion</button>`;
    companion.replaceWith(separate);
    return t.innerHTML;
  };
  function updateGraph(home,rebuild=false){
    const s=stateOf(home),m=metrics(s),phase=phases[phaseFor(s.day)];
    if(rebuild)home.querySelector('.precision-plot-content').innerHTML=plot(s);
    home.querySelector('[data-hormone-cursor]').style.transform=`translateX(${m.x(s.day)}px)`;
    profiles.forEach(h=>{const dot=home.querySelector(`[data-hormone-dot="${h.key}"]`);dot.setAttribute('cy',m.y(value(h,s.day)));});
    home.querySelector('[data-hormone-day]').textContent=`Day ${s.day} · ${phase.name}`;
    home.querySelector('[data-hormone-range]').value=s.day;
    const tooltip=home.querySelector('[data-chart-tooltip]');tooltip.innerHTML=`${date(s.day)} <strong>Day ${s.day}</strong>`;tooltip.style.left=`${Math.max(18,Math.min(82,m.x(s.day)/336*100))}%`;
    const slider=home.querySelector('[data-hormone-plot]');slider.setAttribute('aria-valuenow',s.day);slider.setAttribute('aria-valuetext',`Day ${s.day}, ${date(s.day)}, ${phase.name} phase`);
    home.querySelector('[data-hormone-readings]').innerHTML=readouts(s);
    const active=profiles.find(h=>h.key===s.focus);
    home.querySelector('[data-pattern-title]').textContent=active?active.name+' pattern':phase.name+' phase';
    home.querySelector('[data-hormone-explanation]').textContent=active?active.copy:phase.copy;
    home.querySelector('.precision-phase-dot').style.background=active?active.color:phase.color;
    home.querySelectorAll('[data-chart-zoom]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.chartZoom===s.zoom)));
    home.querySelector('[data-hormone="all"]').setAttribute('aria-pressed',String(s.focus==='all'));
  }
  function setDay(home,day,direct=false){
    const before=stateOf(home);day=Math.max(1,Math.min(28,Math.round(day)));home.dataset.exploredDay=day;
    home.classList.toggle('is-scrubbing',direct);
    home.querySelector('[data-cycle-range]').value=day;
    home.querySelector('[data-orbit-label]').textContent=day===23?'Period in about':'Exploring cycle day';
    home.querySelector('[data-orbit-metric]').innerHTML=day===23?'6<span>days</span>':`${day}<span>of 28</span>`;
    home.querySelector('[data-orbit-phase]').textContent=phases[phaseFor(day)].name+' phase';
    home.querySelector('[data-orbit-date]').textContent=day===23?'Estimated · Nov 5':date(day)+' · cycle example';
    home.querySelector('[data-orbit-day]').textContent=`Cycle day ${day}${day===23?' · Today':''}`;
    home.querySelector('.precision-status').textContent=`Day ${day} of 28`;
    const dial=home.querySelector('[data-cycle-dial]');dial.setAttribute('aria-valuenow',day);dial.setAttribute('aria-valuetext',`Day ${day}, ${date(day)}, ${phases[phaseFor(day)].name} phase`);
    const cursor=home.querySelector('[data-orbit-cursor]'),prior=+cursor.dataset.angle,target=(day-.5)/28*360,angle=prior+((target-(prior%360)+540)%360)-180;
    cursor.dataset.angle=angle;cursor.style.transform=`rotate(${angle}deg)`;
    updateGraph(home,before.zoom==='phase'&&phaseFor(before.day)!==phaseFor(day));
  }
  function pointerToDay(event,target){
    const home=target.closest('.home-refined'),box=target.getBoundingClientRect();
    if(target.hasAttribute('data-cycle-dial')){const a=(Math.atan2(event.clientY-box.top-box.height/2,event.clientX-box.left-box.width/2)+Math.PI/2+2*Math.PI)%(2*Math.PI);setDay(home,Math.floor(a/Math.PI/2*28)+1,true);}
    else{const m=metrics(stateOf(home)),x=(event.clientX-box.left)/box.width*336;setDay(home,m.from+(x-35)/280*(m.to-m.from),true);}
  }
  document.addEventListener('input',event=>{if(event.target.matches('[data-cycle-range],[data-hormone-range]'))setDay(event.target.closest('.home-refined'),+event.target.value,true);});
  document.addEventListener('change',event=>{if(event.target.matches('[data-cycle-range],[data-hormone-range]'))event.target.closest('.home-refined').classList.remove('is-scrubbing');});
  document.addEventListener('click',event=>{
    const today=event.target.closest('[data-orbit-today],[data-chart-today]');if(today)setDay(today.closest('.home-refined'),23);
    const focus=event.target.closest('[data-hormone]');if(focus){const home=focus.closest('.home-refined');const key=focus.dataset.hormone,retainFocus=document.activeElement===focus;home.dataset.hormoneFocus=key;updateGraph(home,true);if(retainFocus)home.querySelector(`[data-hormone="${key}"]`)?.focus({preventScroll:true});}
    const zoom=event.target.closest('[data-chart-zoom]');if(zoom){const home=zoom.closest('.home-refined');home.dataset.chartRange=zoom.dataset.chartZoom;updateGraph(home,true);}
    const expand=event.target.closest('[data-chart-expand]');if(expand){const home=expand.closest('.home-refined');const expanded=home.dataset.chartExpanded!=='true';home.dataset.chartExpanded=expanded;expand.setAttribute('aria-expanded',expanded);expand.setAttribute('aria-label',expanded?'Compact hormone chart':'Expand hormone chart');updateGraph(home,true);}
    const phase=event.target.closest('[data-home-phase],[data-home-window]');if(phase){const days={menstrual:3,follicular:10,ovulation:15,luteal:23,fertile:13,pms:26,nextPeriod:28};setDay(phase.closest('.home-refined'),days[phase.dataset.homePhase||phase.dataset.homeWindow]||23);}
  });
  document.addEventListener('keydown',event=>{const target=event.target.closest('[data-cycle-dial],[data-hormone-plot]');if(!target)return;const home=target.closest('.home-refined');let day=stateOf(home).day;if(['ArrowRight','ArrowUp'].includes(event.key))day++;else if(['ArrowLeft','ArrowDown'].includes(event.key))day--;else if(event.key==='Home')day=1;else if(event.key==='End')day=28;else return;event.preventDefault();setDay(home,day);});
  document.addEventListener('pointerdown',event=>{const target=event.target.closest('[data-cycle-dial],[data-hormone-plot]');if(!target)return;target.setPointerCapture(event.pointerId);pointerToDay(event,target);});
  document.addEventListener('pointermove',event=>{const target=event.target.closest('[data-cycle-dial],[data-hormone-plot]');if(!target)return;if(target.hasPointerCapture(event.pointerId)||(target.hasAttribute('data-hormone-plot')&&event.pointerType==='mouse'&&event.buttons===0))pointerToDay(event,target);});
  for(const type of ['pointerup','pointercancel','pointerout'])document.addEventListener(type,event=>{const home=event.target.closest('.home-refined');if(home)home.classList.remove('is-scrubbing');});
})();
