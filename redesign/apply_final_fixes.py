from pathlib import Path
root=Path(__file__).parent
p=root/'design.js'
s=p.read_text(encoding='utf8').replace('day>=17&&day<=21','day>=17&&day<=23')
p.write_text(s,encoding='utf8')
p=root/'index.html'
s=p.read_text(encoding='utf8').replace('<link rel="stylesheet" href="pages-refinement.css">','<link rel="stylesheet" href="screeners-refinement.css"><link rel="stylesheet" href="pages-refinement.css">')
p.write_text(s,encoding='utf8')
print('Aligned the example fertile window and loaded source-preserving screeners.')
