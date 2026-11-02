from pathlib import Path
import urllib.request,hashlib,json
root=Path(__file__).parent/'vendor'
root.mkdir(exist_ok=True)
files={
 'motion-14.9.0.js':'https://cdn.jsdelivr.net/npm/motion@14.9.0/dist/motion.js',
 'motion-LICENSE.md':'https://cdn.jsdelivr.net/npm/motion@14.9.0/LICENSE.md'
}
records=[]
for filename,url in files.items():
    data=urllib.request.urlopen(url,timeout=40).read()
    (root/filename).write_bytes(data)
    records.append({'file':filename,'url':url,'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)})
(root/'motion-source.json').write_text(json.dumps({'name':'motion','version':'14.9.0','license':'MIT','source':'https://motion.dev/docs/animate','files':records},indent=2))
print(json.dumps(records))
