"""Four original PNG materials, conservative weighted Rive bones, no scripts."""
from pathlib import Path
import argparse,base64,hashlib,json,math,os,shutil,subprocess,xml.etree.ElementTree as ET
from PIL import Image,ImageChops

ROOT=Path(__file__).parent
SOURCES=ROOT.parents[1]/'assets/pets'
EXPORTS=ROOT.parent/'textured-exports'
CLI=Path('D:/DevData/cyclecare-tools/rive/rive.exe')
PETS=[
 {'id':'luna','name':'Luna','file':'luna-bunny.png','head':(635,770),'headBottom':845,'ear':(440,440),'earBounds':(150,585,10,490),'chest':(625,1000),'arm':(770,900),'armRegion':(735,1018,92,135)},
 {'id':'miso','name':'Miso','file':'miso-cat.png','head':(620,700),'headBottom':755,'ear':(370,370),'earBounds':(150,520,50,430),'chest':(620,1005),'arm':(780,850),'armRegion':(730,1030,100,145)},
 {'id':'maple','name':'Maple','file':'maple-bear.png','head':(625,680),'headBottom':735,'ear':(330,260),'earBounds':(130,485,20,330),'chest':(625,1000),'arm':(825,790),'armRegion':(800,885,110,115)},
 {'id':'pip','name':'Pip','file':'pip-fox.png','head':(585,700),'headBottom':765,'ear':(345,390),'earBounds':(140,500,25,465),'chest':(590,1010),'arm':(730,845),'armRegion':(675,1045,90,145)}
]
def node(parent,kind,**kw):return ET.SubElement(parent,kind,{k:str(v) for k,v in kw.items()})
def pack_int(n):
    result=[]
    while n>=128:result.append((n&127)|128);n>>=7
    return bytes(result+[n])
def smooth(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)));return t*t*(3-2*t)
def vertex_weights(p,x,y):
    x1,x2,y1,y2=p['earBounds']
    ear=smooth(x1,x1+90,x)*(1-smooth(x2-110,x2,x))*(1-smooth(y2-100,y2,y))*.9
    chest=math.exp(-((x-p['chest'][0])/205)**2-((y-p['chest'][1])/155)**2)*.72
    ax,ay,rx,ry=p['armRegion'];arm=math.exp(-((x-ax)/rx)**2-((y-ay)/ry)**2)*smooth(p['arm'][1]-40,p['arm'][1]+85,y)*.7
    head=(1-smooth(p['headBottom']-115,p['headBottom']+15,y))*.9
    regions=[ear,chest,arm,head]
    # Four-bone-per-vertex limit: anchor + the strongest three regions.
    chosen=sorted(enumerate(regions),key=lambda q:q[1],reverse=True)[:3]
    influences=[(1,max(.025,1-sum(v for _,v in chosen)))]+[(i+2,v) for i,v in chosen]
    total=sum(v for _,v in influences);values=[round(v/total*255) for _,v in influences];values[0]+=255-sum(values)
    return sum(index<<(8*i) for i,(index,_) in enumerate(influences)),sum(v<<(8*i) for i,v in enumerate(values))
def condition(parent,target):
    c=node(parent,'TransitionViewModelCondition',opValue='equal');cmp=node(c,'TransitionPropertyViewModelComparator');b=node(cmp,'BindablePropertyNumber')
    node(b,'DataBindContext',sourcePathIds='0:140-0:145',propertyKey=636);node(c,'TransitionValueNumberComparator',value=target)
def write_project(p,reference=False):
    source=SOURCES/p['file'];width,height=Image.open(source).size
    directory=ROOT/'original-projects'/p['id']/('reference' if reference else 'rig');directory.mkdir(parents=True,exist_ok=True)
    doc=ET.Element('Rive',{'version':'1','kind':'fragment'})
    art=node(doc,'Artboard',name=p['name']+'Original',width=width,height=height,id='0:2',styleId='0:5',defaultStateMachineId='0:7',viewModelId='0:140',viewModelInstanceId='0:141')
    node(art,'LayoutComponentStyle',name='Original clay material',id='0:5')
    image=node(art,'Image',x=width/2,y=height/2,assetId='0:70',name='Original unmodified PNG texture',id='0:30')
    if not reference:
        d=22
        boundary=[(i,0) for i in range(d+1)]+[(d,j) for j in range(1,d+1)]+[(i,d) for i in range(d-1,-1,-1)]+[(0,j) for j in range(d-1,0,-1)]
        inside=[(i,j) for j in range(1,d) for i in range(1,d)]
        vertices=boundary+inside;index={v:i for i,v in enumerate(vertices)};triangles=[]
        for j in range(d):
            for i in range(d):
                a,b,c,e=index[i,j],index[i+1,j],index[i+1,j+1],index[i,j+1];triangles.extend([a,b,c,a,c,e])
        mesh=node(image,'Mesh',triangleIndexBytes=base64.b64encode(b''.join(pack_int(i) for i in triangles)).decode(),name='Original texture weighted mesh',id='0:31')
        for k,(i,j) in enumerate(vertices):
            x=i/d*width;y=j/d*height;indices,weights=vertex_weights(p,x,y)
            v=node(mesh,'ContourMeshVertex' if k<len(boundary) else 'MeshVertex',x=x-width/2,y=y-height/2,u=x/width,v=y/height,name=f'UV_{i}_{j}')
            node(v,'Weight',indices=indices,values=weights)
        skin=node(mesh,'Skin',tx=width/2,ty=height/2,name='Original image bind transform')
        bones=[('Anchor',(0,0)),('Ear',p['ear']),('Chest',p['chest']),('Arm',p['arm']),('Head',p['head'])]
        for k,(name,(x,y)) in enumerate(bones):
            node(skin,'Tendon',boneId=f'0:{40+k}',tx=x,ty=y,name=name+' bind')
            node(art,'RootBone',x=x,y=y,length=30,id=f'0:{40+k}',name=name)
    machine=node(art,'StateMachine',name='OriginalCompanionActions',id='0:7');layer=node(machine,'StateMachineLayer',name='Gentle original-material actions',id='0:8')
    entry=node(layer,'EntryState',x=0,y=0);node(entry,'StateTransition',stateToId='0:20')
    node(layer,'AnyState',x=400,y=-160);node(layer,'ExitState',x=600,y=-160)
    actions=[('Idle',0,240),('Breathe',1,360),('Listen',2,240),('SmallReach',3,240)]
    for label,action,duration in actions:
        state=node(layer,'AnimationState',animationId=f'0:{60+action}',id=f'0:{20+action}',x=200+action*200,y=action%2*200,reset='true')
        for _,target,_ in actions:
            if target!=action:condition(node(state,'StateTransition',stateToId=f'0:{20+target}',duration=180),target)
    for label,action,duration in actions:
        timeline=node(art,'LinearAnimation',name=label,fps=60,duration=duration,loopValue='loop',id=f'0:{60+action}')
        if reference:continue
        def track(bone,key,values):
            obj=node(timeline,'KeyedObject',objectId=f'0:{bone}');prop=node(obj,'KeyedProperty',propertyKey=key)
            for frame,val in values:
                k=node(prop,'KeyFrameDouble',frame=frame,value=val,interpolationType='cubic');node(k,'CubicEaseInterpolator',x1='.23',y1='1',x2='.32',y2='1')
        mid=duration/2
        amplitudes={0:(.014,1.006,1.006,.008,.005),1:(.025,1.021,1.025,.012,.009),2:(.045,1.008,1.008,.016,-.024),3:(.022,1.012,1.01,.065,.014)}[action]
        ear,sx,sy,arm,head=amplitudes
        for bone,key,amount in [(41,15,ear),(42,16,sx),(42,17,sy),(43,15,arm),(44,15,head)]:
            neutral=1 if key in (16,17) else 0
            track(bone,key,[(0,neutral),(mid,amount),(duration,neutral)])
    vm=node(doc,'ViewModel',name='OriginalCompanion',id='0:140',defaultInstanceId='0:141')
    node(vm,'ViewModelPropertyNumber',name='action',id='0:145');instance=node(vm,'ViewModelInstance',name='Default',id='0:141',exports='true');node(instance,'ViewModelInstanceNumber',viewModelPropertyId='0:145',propertyValue=0)
    node(doc,'ImageAsset',name=p['name']+'OriginalMaterial',id='0:70',file=os.path.relpath(source,directory).replace('\\','/'))
    ET.indent(doc,space='  ');(directory/'scene.rml').write_text(ET.tostring(doc,encoding='unicode'))
    (directory/'rive.yaml').write_text('name: '+p['id']+('-reference' if reference else '-original')+'\n')
    return directory,source
def command(cli,*args):
    r=subprocess.run([str(cli),*map(str,args)],capture_output=True,text=True)
    if r.returncode:raise RuntimeError(r.stdout+r.stderr)
    return r.stdout+r.stderr
def difference(a,b):
    delta=ImageChops.difference(Image.open(a).convert('RGB'),Image.open(b).convert('RGB'))
    return {'bounds':delta.getbbox(),'max_channel_delta':max(max(c) for c in delta.getextrema()),'changed_pixels':sum(1 for px in delta.get_flattened_data() if px!=(0,0,0))}
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--cli',type=Path,default=CLI);parser.add_argument('--only');args=parser.parse_args()
    EXPORTS.mkdir(exist_ok=True);report=[]
    for p in PETS:
        if args.only and args.only!=p['id']:continue
        reference,source=write_project(p,True);rig,_=write_project(p,False)
        for directory in [reference,rig]:
            (directory/'verify.txt').write_text(command(args.cli,directory,'--verify'))
            inspection=command(args.cli,'inspect',directory,'--summary');(directory/'inspect.json').write_text(inspection)
            assert json.loads(inspection)['problems']==[],inspection
            (directory/'build.txt').write_text(command(args.cli,directory,'--once'))
        renders=rig.parent/'renders';renders.mkdir(exist_ok=True)
        capture=lambda directory,file,*flags:command(args.cli,directory,f'--screenshot={renders/file}','--viewport=480x480','--fit=contain',*flags)
        capture(reference,'reference.png');capture(rig,'rest.png')
        rest=difference(renders/'reference.png',renders/'rest.png');assert rest['max_channel_delta']<=2,rest
        states=[]
        for name,action in [('idle',0),('breathe',1),('listen',2),('reach',3)]:
            capture(rig,name+'.png',f'--data=action={action}','--advance=90')
            diff=difference(renders/'rest.png',renders/(name+'.png'));assert diff['changed_pixels']>1000,(p['id'],name,diff)
            states.append({'state':name,'action':action,'frame':90,'render':str((renders/(name+'.png')).relative_to(ROOT)).replace('\\','/'),'difference_vs_rest':diff})
        binary=rig/'build'/f'{p["id"]}-original.riv';exported=EXPORTS/f'{p["id"]}-original.riv';shutil.copyfile(binary,exported)
        report.append({'id':p['id'],'name':p['name'],'source':p['file'],'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'riv':exported.name,'bytes':exported.stat().st_size,'riv_sha256':hashlib.sha256(exported.read_bytes()).hexdigest(),'mesh_vertices':529,'mesh_triangles':968,'root_bones':5,'scripts':0,'inspect_problems':[],'rest_comparison':rest,'states':states})
    result={'cli_version':'1.8.0','original_pngs_unmodified':True,'physics_note':'authored conservative bone motion, not mass-spring simulation','pets':report}
    (ROOT/'all-four-report.json').write_text(json.dumps(result,indent=2));(EXPORTS/'manifest.json').write_text(json.dumps(result,indent=2))
    print(json.dumps([{'pet':r['id'],'riv_bytes':r['bytes'],'rest_max_delta':r['rest_comparison']['max_channel_delta'],'states':len(r['states'])} for r in report]))
if __name__=='__main__':main()
