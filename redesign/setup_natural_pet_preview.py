from pathlib import Path
import hashlib,json,urllib.request
root=Path(__file__).parent
p=root/'index.html'
s=p.read_text().replace('pet-support.css?v=6','pet-support.css?v=8').replace('design.js?v=clay-pets-7','design.js?v=natural-pets-8')
if 'pet-natural.css' not in s:s=s.replace('</head>','<link rel="stylesheet" href="pet-natural.css?v=8"></head>')
p.write_text(s)
v=root/'vendor'
try:(v/'three-LICENSE').write_bytes(urllib.request.urlopen('https://raw.githubusercontent.com/mrdoob/three.js/r183/LICENSE',timeout=15).read())
except Exception as e:print('License retrieval:',e)
(v/'three-source.json').write_text(json.dumps({'release':'r183','source':'https://github.com/mrdoob/three.js/tree/r183','license':'MIT','files':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in v.glob('three-*.js')},'modification':'module import points at locally named three-core.min.js'},indent=2))
print('Natural pet preview wired; Three.js source manifest written.')
