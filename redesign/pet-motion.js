/* Explicit motion controls for this review prototype, independent of health data. */
window.CycleCarePets=(()=>{
  const reduced=matchMedia('(prefers-reduced-motion: reduce)');
  let choice=['on','off'].includes(params.get('motion'))?params.get('motion'):'system';
  const active=new Set();
  const enabled=()=>choice==='on'||(choice==='system'&&!reduced.matches);
  const poses={
    cuddle:[{transform:'translateY(0) rotate(0) scale(1)'},{transform:'translateY(-23px) rotate(-8deg) scale(1.07)',offset:.35},{transform:'translateY(-9px) rotate(7deg) scale(1.035)',offset:.67},{transform:'translateY(0) rotate(0) scale(1)'}],
    feed:[{transform:'rotate(0) scale(1)'},{transform:'translateY(5px) rotate(-9deg) scale(1.055,.96)',offset:.3},{transform:'translateY(-6px) rotate(7deg) scale(1.035)',offset:.65},{transform:'rotate(0) scale(1)'}],
    water:[{transform:'translateY(0) rotate(0)'},{transform:'translateY(7px) rotate(8deg)',offset:.3},{transform:'translateY(-8px) rotate(-6deg)',offset:.65},{transform:'translateY(0) rotate(0)'}]
  };
  function react(image,action='cuddle'){
    if(!image||!enabled())return;
    image.getAnimations().filter(a=>a.id==='companion-reaction').forEach(a=>a.cancel());
    const animation=image.animate(poses[action]||poses.cuddle,{duration:900,easing:'cubic-bezier(.23,1,.32,1)',id:'companion-reaction'});
    active.add(animation);animation.finished.catch(()=>{}).finally(()=>active.delete(animation));
  }
  function apply(){
    document.documentElement.dataset.motion=enabled()?'on':'off';
    if(!enabled())active.forEach(a=>a.cancel());
    document.querySelectorAll('[data-motion-toggle]').forEach(button=>{
      const label=enabled()?'Pause motion':'Play motion';
      if(button.textContent!==label)button.textContent=label;
      if(button.getAttribute('aria-pressed')!==String(enabled()))button.setAttribute('aria-pressed',String(enabled()));
      button.setAttribute('aria-label',enabled()?'Pause pet and chart animations':'Play pet and chart animations');
    });
  }
  function addCompanionControl(){
    document.querySelectorAll('.habitat').forEach(habitat=>{
      if(habitat.classList.contains('support-stage'))return;
      if(habitat.closest('.content')?.querySelector('.companion-motion-controls'))return;
      const controls=document.createElement('div');controls.className='companion-motion-controls';
      controls.innerHTML='<span>A little life. A little company.</span><button class="motion-control" data-motion-toggle>Play motion</button>';
      habitat.after(controls);
    });
  }
  reduced.addEventListener('change',apply);
  document.addEventListener('click',event=>{
    const toggle=event.target.closest('[data-motion-toggle]');
    if(toggle){choice=enabled()?'off':'on';apply();if(enabled())react(toggle.closest('.phone')?.querySelector('[data-pet-art]'));}
    const hello=event.target.closest('[data-pet-hello]');if(hello)react(hello.querySelector('[data-pet-art]'));
  });
  const observer=new MutationObserver(records=>{if(records.some(r=>r.addedNodes.length)){addCompanionControl();apply();}});
  observer.observe(document.querySelector('#app'),{childList:true,subtree:true});
  apply();
  return {react,enabled,setMotion:value=>{choice=value;apply();}};
})();
