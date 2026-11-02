from pathlib import Path
import re
root=Path(__file__).parent
p=root/'home-orbit.js'
s=p.read_text(encoding='utf-8')
# Parenthesize powers before applying a unary minus (required by JavaScript).
s=re.sub(r'Math.exp\(-\(\((.*?)\)\/(.*?)\)\*\*2\)',r'Math.exp(-(((\1)/\2)**2))',s)
p.write_text(s,encoding='utf-8')
p=root/'design.js'
s=p.read_text(encoding='utf-8').replace("'pages-refinement.js','pet-motion.js'", "'pages-refinement.js','home-orbit.js','pet-motion.js'")
s=s.replace('s.src=src;', "s.src=src+'?v=home-orbit-3';")
p.write_text(s,encoding='utf-8')
p=root/'index.html'
s=p.read_text().replace('href="pet-motion.css"','href="home-orbit.css?v=3"><link rel="stylesheet" href="pet-motion.css?v=3"').replace('src="design.js"','src="design.js?v=home-orbit-3"')
p.write_text(s)
print('Home circle, linked hormone graph and visible motion controls installed.')
