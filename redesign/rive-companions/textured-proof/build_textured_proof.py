"""Prove original bitmap material survives a real Rive weighted mesh rig."""
from pathlib import Path
import base64,hashlib,json,math,shutil,subprocess,xml.etree.ElementTree as ET
from PIL import Image,ImageChops

ROOT=Path(__file__).parent
CLI=Path('D:/DevData/cyclecare-tools/rive/rive.exe')
SOURCE=ROOT.parents[1]/'assets/pets/luna-bunny.png'
SIZE=Image.open(SOURCE).size[0]
def node(parent,kind,**kwargs):return ET.SubElement(parent,kind,{k:str(v) for k,v in kwargs.items()})
def varuint(n):
    out=[]
    while n>=128:out.append((n&127)|128);n>>=7
    return bytes(out+[n])
def smooth(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)));return t*t*(3-2*t)
def weights(x,y):
    ear=(1-smooth(390,490,y))*smooth(130,230,x)*(1-smooth(470,610,x))*.95
    chest=math.exp(-((x-625)/210)**2-((y-1000)/150)**2)*.72
    arm=math.exp(-((x-735)/92)**2-((y-1018)/135)**2)*smooth(835,960,y)*.85
    base=max(.02,1-ear-chest-arm)
    raw=[base,ear,chest,arm];total=sum(raw);vals=[round(v/total*255) for v in raw];vals[0]+=255-sum(vals)
    return sum(v<<(8*i) for i,v in enumerate(vals))
def machine(art):
    sm=node(art,'StateMachine',name='TexturedCompanion',id='0:7');layer=node(sm,'StateMachineLayer',name='Material-preserving motion',id='0:8')
    entry=node(layer,'EntryState',x=0,y=0);node(entry,'StateTransition',stateToId='0:12')
    node(layer,'AnimationState',x=200,y=0,animationId='0:6',id='0:12')
    node(layer,'AnyState',x=400,y=-120);node(layer,'ExitState',x=600,y=-120)
def make(reference=False):
    directory=ROOT/('reference' if reference else 'mesh');directory.mkdir(exist_ok=True)
    doc=ET.Element('Rive',{'version':'1','kind':'fragment'})
    art=node(doc,'Artboard',name='OriginalClayLuna',width=SIZE,height=SIZE,id='0:2',styleId='0:5',defaultStateMachineId='0:7')
    node(art,'LayoutComponentStyle',name='Original bitmap artboard',id='0:5')
    picture=node(art,'Image',assetId='0:60',x=SIZE/2,y=SIZE/2,name='Original clay PNG texture',id='0:20')
    if not reference:
        divisions=20
        boundary=[(i,0) for i in range(divisions+1)]+[(divisions,j) for j in range(1,divisions+1)]+[(i,divisions) for i in range(divisions-1,-1,-1)]+[(0,j) for j in range(divisions-1,0,-1)]
        interior=[(i,j) for j in range(1,divisions) for i in range(1,divisions)]
        grid=boundary+interior;index={v:i for i,v in enumerate(grid)}
        triangles=[]
        for j in range(divisions):
            for i in range(divisions):
                a,b,c,d=index[i,j],index[i+1,j],index[i+1,j+1],index[i,j+1]
                triangles.extend([a,b,c,a,c,d])
        data=base64.b64encode(b''.join(varuint(i) for i in triangles)).decode()
        mesh=node(picture,'Mesh',name='Original texture deformation mesh',triangleIndexBytes=data,id='0:21')
        for number,(i,j) in enumerate(grid):
            x=i/divisions*SIZE;y=j/divisions*SIZE
            v=node(mesh,'ContourMeshVertex' if number<len(boundary) else 'MeshVertex',x=x-SIZE/2,y=y-SIZE/2,u=x/SIZE,v=y/SIZE,name=f'UV_{i}_{j}')
            node(v,'Weight',indices=1|(2<<8)|(3<<16)|(4<<24),values=weights(x,y))
        skin=node(mesh,'Skin',tx=SIZE/2,ty=SIZE/2,name='Image bind transform')
        bones=[('Base',0,0),('EarLeft',445,440),('Chest',625,1000),('ArmRight',770,900)]
        for i,(name,x,y) in enumerate(bones):
            node(skin,'Tendon',boneId=f'0:{40+i}',tx=x,ty=y,name=name+' bind')
            node(art,'RootBone',x=x,y=y,length=40,name=name,id=f'0:{40+i}')
    machine(art)
    animation=node(art,'LinearAnimation',fps=60,duration=240,loopValue='loop',name='Weighted breathing and helpful reach',id='0:6')
    if not reference:
        def track(bone,key,values):
            obj=node(animation,'KeyedObject',objectId=bone);prop=node(obj,'KeyedProperty',propertyKey=key)
            for frame,value in values:
                k=node(prop,'KeyFrameDouble',frame=frame,value=value,interpolationType='cubic');node(k,'CubicEaseInterpolator',x1='.23',y1='1',x2='.32',y2='1')
        track('0:41',15,[(0,0),(65,-.08),(120,.045),(240,0)])
        track('0:42',16,[(0,1),(120,1.026),(240,1)])
        track('0:42',17,[(0,1),(120,1.017),(240,1)])
        track('0:43',15,[(0,0),(65,.14),(125,.10),(240,0)])
    node(doc,'ImageAsset',file='../../../assets/pets/luna-bunny.png',name='Original unmodified Luna',id='0:60')
    ET.indent(doc,space='  ')
    (directory/'scene.rml').write_text(ET.tostring(doc,encoding='unicode'))
    (directory/'rive.yaml').write_text('name: '+('reference' if reference else 'textured-luna')+'\n')
    return directory
def run(*args):
    r=subprocess.run([str(CLI),*map(str,args)],capture_output=True,text=True)
    if r.returncode:raise RuntimeError(r.stdout+r.stderr)
    return r.stdout+r.stderr
def main():
    reference=make(True);mesh=make(False)
    report={'cli':'Rive 1.8.0','source':str(SOURCE),'source_sha256':hashlib.sha256(SOURCE.read_bytes()).hexdigest(),'source_dimensions':Image.open(SOURCE).size,'mesh_vertices':441,'mesh_triangles':800,'bones':4,'scripts':0}
    for directory in [reference,mesh]:
        (directory/'verify.txt').write_text(run(directory,'--verify'))
        (directory/'inspect.json').write_text(run('inspect',directory,'--summary'))
        (directory/'build.txt').write_text(run(directory,'--once'))
    captures=[('reference.png',reference,0),('mesh-rest.png',mesh,0),('mesh-motion.png',mesh,65)]
    for name,directory,frame in captures:
        command=[str(directory),f'--screenshot={ROOT/name}','--viewport=480x480','--fit=contain']
        if frame:command+=[f'--advance={frame}']
        report[name]={'log':run(*command),'sha256':hashlib.sha256((ROOT/name).read_bytes()).hexdigest()}
    rest=Image.open(ROOT/'mesh-rest.png').convert('RGB');base=Image.open(ROOT/'reference.png').convert('RGB');moving=Image.open(ROOT/'mesh-motion.png').convert('RGB')
    report['rest_vs_original_native_bounds']=ImageChops.difference(base,rest).getbbox()
    report['motion_vs_rest_native_bounds']=ImageChops.difference(rest,moving).getbbox()
    rest_diff=ImageChops.difference(base,rest)
    motion_diff=ImageChops.difference(rest,moving)
    report['rest_max_channel_delta']=max(max(c) for c in rest_diff.getextrema())
    report['rest_changed_pixels']=sum(1 for px in rest_diff.get_flattened_data() if px!=(0,0,0))
    report['motion_changed_pixels']=sum(1 for px in motion_diff.get_flattened_data() if px!=(0,0,0))
    assert report['rest_max_channel_delta']<=1,'Bind pose changed the source appearance'
    assert report['motion_changed_pixels']>1000,'No meaningful mesh deformation observed'
    exported=ROOT/'original-clay-luna.riv'
    shutil.copyfile(mesh/'build/textured-luna.riv',exported)
    report['exported_riv_bytes']=exported.stat().st_size
    report['exported_riv_sha256']=hashlib.sha256(exported.read_bytes()).hexdigest()
    (ROOT/'proof-report.json').write_text(json.dumps(report,indent=2))
    print(json.dumps({'rest_bounds':report['rest_vs_original_native_bounds'],'moving_bounds':report['motion_vs_rest_native_bounds'],'mesh_riv':str(mesh/'build/textured-luna.riv')}))
if __name__=='__main__':main()
