from pathlib import Path
import re,json
root=Path(__file__).parent
p=root/'design.js'
s=p.read_text(encoding='utf-8').replace("'home-precision.js','pet-motion.js'", "'home-precision.js','pet-motion.js','vendor/motion-14.9.0.js','pet-support.js'").replace('home-precision-5','pet-support-6')
p.write_text(s,encoding='utf-8')
p=root/'index.html'
s=p.read_text().replace('home-precision-5','pet-support-6')
if 'pet-support.css' not in s:s=s.replace('</head>','<link rel="stylesheet" href="pet-support.css?v=6"></head>')
p.write_text(s)
p=root/'pet-motion.js'
s=p.read_text().replace("document.querySelectorAll('.habitat').forEach(habitat=>{", "document.querySelectorAll('.habitat').forEach(habitat=>{\n      if(habitat.classList.contains('support-stage'))return;")
p.write_text(s)
p=root/'pet-support.js'
s=p.read_text().replace("cup.position.style.transformBox='view-box';cup.position.style.transformOrigin='184px 250px';cup.position.style.transform=`rotate(${v.propR}deg)`;cup.position.setAttribute('transform','translate(184 250)');", "cup.position.setAttribute('transform',`translate(184 250) rotate(${v.propR})`);")
s=s.replace("liquid.style.transform=`rotate(${v.liquidR}deg)`;", "liquid.setAttribute('transform',`rotate(${v.liquidR})`);")
p.write_text(s)
props=root/'assets/pets/props';props.mkdir(exist_ok=True)
records=[]
for name,geometry in re.findall(r'(water|notebook|pencil|pack|cookie|blanket):`(.*?)`',s,re.S):
    (props/f'{name}.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-80 -70 160 150" role="img" aria-label="{name} companion prop">{geometry}</svg>')
    records.append({'name':name,'file':f'assets/pets/props/{name}.svg'})
(props/'manifest.json').write_text(json.dumps(records,indent=2))
print('Articulated support pets, local Motion engine and 6 vector props installed.')
