from pathlib import Path
root=Path(__file__).parent
p=root/'design.js'
s=p.read_text(encoding='utf8')
start=s.rfind("fetch('assets/icon-data.json')")
assert start>=0
s=s[:start]+'''async function loadDesignScript(src){await new Promise((resolve,reject)=>{const s=document.createElement('script');s.src=src;s.onload=resolve;s.onerror=reject;document.head.append(s);});}
async function bootDesign(){try{ICONS=await fetch('assets/icon-data.json').then(r=>r.json());for(const src of ['home-refinement.js','logging-refinement.js','pages-refinement.js'])await loadDesignScript(src);render();}catch(error){document.querySelector('#app').innerHTML='<p style="padding:40px">Could not load this local design. Start py -3 preview.py, then reload.</p>';console.error(error);}}
bootDesign();
'''
p.write_text(s,encoding='utf8')
print('Bootstrap loads all refinements before first render.')
