from pathlib import Path
root=Path(__file__).parent
p=root/'design.js'
s=p.read_text(encoding='utf-8').replace("'home-orbit.js'","'home-precision.js'").replace('home-orbit-4','home-precision-5')
p.write_text(s,encoding='utf-8')
p=root/'index.html'
s=p.read_text().replace('home-orbit-4','home-precision-5')
if 'home-precision.css' not in s:s=s.replace('</head>','<link rel="stylesheet" href="home-precision.css?v=5"></head>')
p.write_text(s)
print('Precision Home loaded; pets are outside the cycle circle.')
