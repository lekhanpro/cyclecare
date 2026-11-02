from pathlib import Path
import hashlib,json,subprocess,shutil
from PIL import Image,ImageChops
ROOT=Path(__file__).parent
CLI=Path('D:/DevData/cyclecare-tools/rive/rive.exe')
exports=ROOT/'exports';exports.mkdir(exist_ok=True)
report=[]
for pet in ['luna','miso','maple','pip']:
    directory=ROOT/pet
    renders=directory/'renders';renders.mkdir(exist_ok=True)
    states=[('idle',0,1),('blink',0,173),('breathe',1,180),('water',2,70),('checkin',3,70)]
    captured=[]
    for name,action,advance in states:
        output=renders/f'{name}.png'
        command=[str(CLI),str(directory),f'--screenshot={output}',f'--data=action={action}',f'--advance={advance}']
        result=subprocess.run(command,capture_output=True,text=True)
        if result.returncode:raise RuntimeError(result.stdout+result.stderr)
        captured.append({'state':name,'action':action,'advance_frames':advance,'file':str(output.relative_to(ROOT)).replace('\\','/'),'sha256':hashlib.sha256(output.read_bytes()).hexdigest()})
    base=Image.open(renders/'idle.png').convert('RGB')
    differences={}
    for name,_,_ in states[1:]:
        image=Image.open(renders/f'{name}.png').convert('RGB')
        delta=ImageChops.difference(base,image)
        assert delta.getbbox(),pet+' '+name+' did not change'
        differences[name]={'changed_bounds':delta.getbbox(),'changed_pixels':sum(1 for px in delta.getdata() if px!=(0,0,0))}
    binary=directory/'build'/f'{pet}.riv'
    exported=exports/f'{pet}.riv';shutil.copyfile(binary,exported)
    inspect=json.loads((directory/'inspect.txt').read_text())
    assert inspect['problems']==[],inspect['problems']
    report.append({'pet':pet,'riv_file':str(exported.relative_to(ROOT)).replace('\\','/'),'riv_bytes':exported.stat().st_size,'riv_sha256':hashlib.sha256(exported.read_bytes()).hexdigest(),'inspect_problems':inspect['problems'],'states':captured,'visible_differences':differences})
(ROOT/'render-report.json').write_text(json.dumps(report,indent=2))
print(json.dumps([{'pet':r['pet'],'bytes':r['riv_bytes'],'visible_states':list(r['visible_differences'])} for r in report]))
