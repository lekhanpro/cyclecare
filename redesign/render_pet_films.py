"""Render authored continuous-mesh actions from original art into local H.264 clips.
No AI video service, source-image edits, or app/health data are involved.
"""
from pathlib import Path
import base64,json,subprocess,hashlib
from playwright.sync_api import sync_playwright
import imageio_ffmpeg
root=Path(__file__).parent
out=root/'assets/pets/films';out.mkdir(parents=True,exist_ok=True)
report={'engine':'Three.js r183 continuous original-image mesh','fps':24,'size':[480,510],'clips':[]}
with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True,args=['--enable-unsafe-swiftshader','--renderer-process-limit=1'])
    page=browser.new_page(viewport={'width':480,'height':510})
    page.goto('http://127.0.0.1:4178/pet-film-studio.html')
    page.evaluate('studioReady')
    durations=page.evaluate('CycleCareNatural.lengths')
    for index in range(4):
        pet=page.evaluate('(i)=>setupPet(i)',index)
        folder=out/pet;folder.mkdir(exist_ok=True)
        for action,duration in durations.items():
            target=folder/(action+'.mp4');frames=round(duration*24)
            if not target.exists():
                cmd=[imageio_ffmpeg.get_ffmpeg_exe(),'-y','-loglevel','error','-f','image2pipe','-vcodec','png','-framerate','24','-i','pipe:0','-an','-c:v','libx264','-preset','fast','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',str(target)]
                process=subprocess.Popen(cmd,stdin=subprocess.PIPE,stderr=subprocess.PIPE)
                try:
                    for frame in range(frames):
                        data=page.evaluate('([a,t])=>renderPetFrame(a,t)',[action,frame/24])
                        process.stdin.write(base64.b64decode(data))
                    process.stdin.close();error=process.stderr.read().decode();code=process.wait()
                    if code:raise RuntimeError(error)
                except Exception:
                    process.kill();raise
            report['clips'].append({'pet':pet,'action':action,'file':str(target.relative_to(root)).replace('\\','/'),'frames':frames,'seconds':frames/24,'bytes':target.stat().st_size,'sha256':hashlib.sha256(target.read_bytes()).hexdigest()})
            print(pet,action,target.stat().st_size,flush=True)
        (out/'manifest.json').write_text(json.dumps(report,indent=2))
    browser.close()
print('36 local MP4 actions rendered. No production Flutter code changed.')
