"""Convert the delivered layered SVGs into editable, no-script Rive projects.

Uses only Python stdlib and the official CLI. Not a general-purpose SVG importer:
this converter intentionally supports the shapes used by these four source rigs.
"""
from pathlib import Path
import argparse, hashlib, json, math, re, subprocess, xml.etree.ElementTree as ET

ROOT=Path(__file__).parent
SOURCES=ROOT.parent/'assets/pets/rigs'
DEFAULT_CLI=Path('D:/DevData/cyclecare-tools/rive/rive.exe')
SVGNS='{http://www.w3.org/2000/svg}'
def tag(e):return e.tag.rsplit('}',1)[-1]
def f(v):return f'{float(v):.6g}'
def attrs(**kw):return {k:f(v) if isinstance(v,(float,int)) else str(v) for k,v in kw.items()}
def color(s,alpha=1):
    s=s.lstrip('#');s=''.join(c*2 for c in s) if len(s)==3 else s
    return f'{round(max(0,min(1,alpha))*255):02X}'+s.upper()

def parse_path(d):
    tokens=re.findall(r'[A-Za-z]|[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][-+]?\d+)?',d)
    contours=[];vertices=[];i=0;cmd=None;at=complex(0,0);start=at;previous_control=None
    def vertex(p):return {'p':p,'in':p,'out':p}
    def finish(closed=False):
        nonlocal vertices
        if vertices:
            if closed and len(vertices)>1 and abs(vertices[-1]['p']-vertices[0]['p'])<.00001:
                vertices[0]['in']=vertices[-1]['in'];vertices.pop()
            contours.append((vertices,closed))
        vertices=[]
    while i<len(tokens):
        if tokens[i].isalpha():cmd=tokens[i];i+=1
        if cmd is None:raise ValueError('Path without command')
        absolute=cmd.isupper();c=cmd.upper()
        if c=='Z':finish(True);at=start;cmd=None;previous_control=None;continue
        count={'M':2,'L':2,'H':1,'V':1,'C':6,'Q':4,'S':4,'T':2}.get(c)
        if count is None:raise ValueError(f'Unsupported path command {cmd}')
        values=list(map(float,tokens[i:i+count]));i+=count
        def point(j):
            p=complex(values[j],values[j+1]);return p if absolute else p+at
        if c=='M':
            finish();at=point(0);start=at;vertices=[vertex(at)];cmd='L' if absolute else 'l';previous_control=None;continue
        if not vertices:vertices=[vertex(at)]
        if c=='L':end=point(0);vertices.append(vertex(end));previous_control=None
        elif c=='H':end=complex(values[0] if absolute else at.real+values[0],at.imag);vertices.append(vertex(end));previous_control=None
        elif c=='V':end=complex(at.real,values[0] if absolute else at.imag+values[0]);vertices.append(vertex(end));previous_control=None
        elif c in ('C','S'):
            c1=point(0) if c=='C' else (2*at-previous_control if previous_control is not None else at)
            c2=point(2 if c=='C' else 0);end=point(4 if c=='C' else 2)
            vertices[-1]['out']=c1;v=vertex(end);v['in']=c2;vertices.append(v);previous_control=c2
        else:
            q=point(0) if c=='Q' else (2*at-previous_control if previous_control is not None else at)
            end=point(2 if c=='Q' else 0);vertices[-1]['out']=at+(q-at)*2/3;v=vertex(end);v['in']=end+(q-end)*2/3;vertices.append(v);previous_control=q
        at=end
    finish()
    return contours

class Converter:
    def __init__(self,manifest):
        self.spec=manifest;self.serial=100;self.parts={};self.gradients={};self.clips={};self.warnings=[]
    def ident(self):self.serial+=1;return f'0:{self.serial}'
    def node(self,parent,kind,**kw):return ET.SubElement(parent,kind,attrs(**kw))
    def paint(self,parent,kind,fill,bbox,opacity=1,**extra):
        paint=self.node(parent,kind,**extra)
        if fill.startswith('url('):
            key=fill[5:-1];gradient=self.gradients[key];a=gradient.attrib
            xmin,ymin,xmax,ymax=bbox;w=max(1,xmax-xmin);h=max(1,ymax-ymin)
            def fraction(value,default):return float(value.rstrip('%'))/100 if value.endswith('%') else float(value or default)
            cx=xmin+w*fraction(a.get('cx','50%'),.5);cy=ymin+h*fraction(a.get('cy','50%'),.5)
            radius=max(w,h)*fraction(a.get('r','50%'),.5)
            g=self.node(paint,'RadialGradient',startX=cx,startY=cy,endX=cx+radius,endY=cy,opacity=opacity)
            for stop in gradient:
                off=stop.get('offset','0');position=float(off.rstrip('%'))/(100 if '%' in off else 1)
                self.node(g,'GradientStop',position=position,colorValue=color(stop.get('stop-color','#000000'),float(stop.get('stop-opacity','1'))))
        else:self.node(paint,'SolidColor',colorValue=color(fill,opacity))
    def geometry(self,parent,element):
        kind=tag(element);a=element.attrib
        if kind in ('ellipse','circle'):
            x=float(a.get('cx',0));y=float(a.get('cy',0));rx=float(a.get('rx',a.get('r',0)));ry=float(a.get('ry',a.get('r',0)))
            self.node(parent,'Ellipse',x=x,y=y,width=rx*2,height=ry*2)
            return (x-rx,y-ry,x+rx,y+ry)
        if kind!='path':raise ValueError(f'Unexpected SVG shape {kind}')
        coords=[]
        for vertices,closed in parse_path(a['d']):
            path=self.node(parent,'PointsPath',isClosed=str(closed).lower())
            for v in vertices:
                p=v['p'];inside=v['in']-p;outside=v['out']-p
                self.node(path,'CubicDetachedVertex',x=p.real,y=p.imag,inRotation=math.atan2(inside.imag,inside.real),inDistance=abs(inside),outRotation=math.atan2(outside.imag,outside.real),outDistance=abs(outside))
                coords.extend([p,v['in'],v['out']])
        return (min(p.real for p in coords),min(p.imag for p in coords),max(p.real for p in coords),max(p.imag for p in coords))
    def convert(self,element,parent):
        kind=tag(element);a=element.attrib
        if kind in ('defs','title','desc'):return
        if kind in ('svg','g'):
            container=parent
            part=a.get('data-part');transform=a.get('transform','')
            if kind=='g':
                if part and part in self.spec['joints']:
                    px,py=self.spec['joints'][part];ident=self.ident();self.parts[part]={'id':ident,'x':px,'y':py}
                    container=self.node(parent,'Node',x=px,y=py,opacity=a.get('opacity','1'),name=part,id=ident)
                    container=self.node(container,'Node',x=-px,y=-py,name=part+' artwork coordinates')
                else:container=self.node(parent,'Node',opacity=a.get('opacity','1'),name=part or 'SVG group')
                for name,args in re.findall(r'(\w+)\(([^)]+)\)',transform):
                    v=[float(s) for s in re.split('[, ]+',args.strip())]
                    if name=='rotate':
                        cx,cy=(v+[0,0])[1:3];container=self.node(container,'Node',x=cx,y=cy,rotation=math.radians(v[0]));container=self.node(container,'Node',x=-cx,y=-cy)
                    elif name=='translate':container=self.node(container,'Node',x=v[0],y=v[1] if len(v)>1 else 0)
                    elif name=='scale':container=self.node(container,'Node',scaleX=v[0],scaleY=v[1] if len(v)>1 else v[0])
                    else:raise ValueError('Unsupported SVG transform '+name)
                clip=a.get('clip-path')
                if clip:
                    # The delivered masks only clip face/cream subgroups; pass it
                    # down to each leaf to preserve the same mask hierarchy.
                    for child in element:
                        child.attrib.setdefault('clip-path',clip)
            for child in reversed(list(element)):self.convert(child,container)
            return
        if kind not in ('path','ellipse','circle'):raise ValueError('Unsupported SVG element '+kind)
        shape=self.node(parent,'Shape',opacity=a.get('opacity','1'),name=a.get('data-part',kind),id=self.ident())
        bbox=self.geometry(shape,element)
        fill=a.get('fill','#000000')
        if fill!='none':self.paint(shape,'Fill',fill,bbox,float(a.get('fill-opacity','1')))
        stroke=a.get('stroke')
        if stroke and stroke!='none':self.paint(shape,'Stroke',stroke,bbox,float(a.get('stroke-opacity','1')),thickness=a.get('stroke-width','1'),cap=a.get('stroke-linecap','butt'),join=a.get('stroke-linejoin','miter'))
        clip=a.get('clip-path')
        if clip:
            key=clip[5:-1];mask=self.clips[key];mask_shape=self.node(parent,'Shape',name='Clip geometry',id=self.ident())
            for geometry in mask:self.geometry(mask_shape,geometry)
            self.node(shape,'ClippingShape',sourceId=mask_shape.get('id'))
    def keys(self,animation,part,key,values,elastic=False):
        if part not in self.parts:return
        obj=self.node(animation,'KeyedObject',objectId=self.parts[part]['id']);prop=self.node(obj,'KeyedProperty',propertyKey=key)
        for frame,val in values:
            keyframe=self.node(prop,'KeyFrameDouble',frame=frame,value=val,interpolationType='elastic' if elastic else 'cubic')
            if elastic:self.node(keyframe,'ElasticInterpolator',amplitude=.12,period=.55,easingValue='easeOut')
            else:self.node(keyframe,'CubicEaseInterpolator',x1=.23,y1=1,x2=.32,y2=1)
    def animation(self,artboard,name,ident,duration,action):
        a=self.node(artboard,'LinearAnimation',name=name,id=ident,fps=60,duration=duration,loopValue='loop')
        # Key the same properties in all clips, so interrupted transitions have
        # a defined pose for every joint instead of inheriting a previous action.
        for part in ['root','body','head','ear-left','ear-right','arm-left','arm-right','scarf','tail','eyes']:
            if action in (0,1) and part in ('ear-left','ear-right'):continue
            self.keys(a,part,15,[(0,0),(duration,0)])
        for part in ['body','eyes']:
            self.keys(a,part,17,[(0,1),(duration,1)])
        if action in (0,1):
            # Remove the neutral body/eye tracks before writing their motion.
            for obj in list(a):
                if obj.get('objectId') in [self.parts[p]['id'] for p in ['body','eyes']]:a.remove(obj)
            self.keys(a,'body',17,[(0,1),(duration/2,1.028 if action==1 else 1.012),(duration,1)])
            self.keys(a,'eyes',17,[(0,1),(duration*.7,1),(duration*.72,.07),(duration*.75,1),(duration,1)])
            self.keys(a,'ear-left',15,[(0,0),(duration/2,-.025),(duration,0)])
            self.keys(a,'ear-right',15,[(0,0),(duration/2,.025),(duration,0)])
        if action in (2,3):
            # Rotations move actual connected SVG arms and their nested palms.
            for obj in list(a):
                if obj.get('objectId') in [self.parts[p]['id'] for p in ['arm-left','arm-right','head']]:a.remove(obj)
            angle=.70 if action==2 else .55
            self.keys(a,'arm-left',15,[(0,0),(35,-angle),(duration-35,-angle),(duration,0)],True)
            self.keys(a,'arm-right',15,[(0,0),(35,angle),(duration-35,angle),(duration,0)],True)
            self.keys(a,'head',15,[(0,0),(45,-.045),(duration-30,.025),(duration,0)])
        for prop,visible in [('water-prop',action==2),('checkin-prop',action==3)]:
            self.keys(a,prop,18,[(0,0),(25,1 if visible else 0),(duration-25,1 if visible else 0),(duration,0)])
        return a
    def condition(self,transition,value):
        c=self.node(transition,'TransitionViewModelCondition',opValue='equal')
        cmp=self.node(c,'TransitionPropertyViewModelComparator');bind=self.node(cmp,'BindablePropertyNumber')
        self.node(bind,'DataBindContext',sourcePathIds='0:40-0:45',propertyKey=636)
        self.node(c,'TransitionValueNumberComparator',value=value)
    def props(self,root):
        for name in ['water-prop','checkin-prop']:
            ident=self.ident();self.parts[name]={'id':ident,'x':160,'y':248}
            node=self.node(root,'Node',x=160,y=248,opacity=0,name=name,id=ident)
            if name=='water-prop':
                shape=self.node(node,'Shape',name='Water glass');self.node(shape,'Rectangle',width=35,height=40,cornerRadiusTL=6)
                self.node(self.node(shape,'Fill'),'SolidColor',colorValue='FFE9F0EF')
                shape=self.node(node,'Shape',y=4,name='Water');self.node(shape,'Rectangle',width=30,height=27,cornerRadiusTL=4)
                self.node(self.node(shape,'Fill'),'SolidColor',colorValue='FF95BBB1')
            else:
                shape=self.node(node,'Shape',name='Check-in notebook');self.node(shape,'Rectangle',width=52,height=53,cornerRadiusTL=6)
                self.node(self.node(shape,'Fill'),'SolidColor',colorValue='FFFFF9EF')
                for y in [-10,0,10]:
                    s=self.node(node,'Shape',x=3,y=y);self.node(s,'Rectangle',width=28,height=2,cornerRadiusTL=1);self.node(self.node(s,'Fill'),'SolidColor',colorValue='FFB4B29C')
            node[:]=list(reversed(list(node)))
    def build(self):
        source=SOURCES/self.spec['file'];svg=ET.parse(source).getroot()
        self.gradients={n.get('id'):n for n in svg.iter() if tag(n)=='radialGradient'}
        self.clips={n.get('id'):n for n in svg.iter() if tag(n)=='clipPath'}
        document=ET.Element('Rive',{'version':'1','kind':'fragment'})
        art=self.node(document,'Artboard',width=320,height=340,name=self.spec['name'],id='0:2',styleId='0:5',defaultStateMachineId='0:7',viewModelId='0:40',viewModelInstanceId='0:41')
        self.node(art,'LayoutComponentStyle',name='Companion artboard',id='0:5')
        self.props(art)
        self.convert(svg,art)
        machine=self.node(art,'StateMachine',name='CompanionActions',id='0:7');layer=self.node(machine,'StateMachineLayer',name='Helpful actions',id='0:8')
        entry=self.node(layer,'EntryState',x=0,y=0);self.node(entry,'StateTransition',stateToId='0:20')
        self.node(layer,'AnyState',x=400,y=-200);self.node(layer,'ExitState',x=600,y=-200)
        actions=[('Idle',0,240),('Breathe',1,360),('Bring water',2,240),('Help check in',3,240)]
        for label,action,duration in actions:
            state=self.node(layer,'AnimationState',x=200+action*200,y=action%2*180,animationId=f'0:{60+action}',id=f'0:{20+action}',reset='true')
            for _,target,_ in actions:
                if target!=action:
                    transition=self.node(state,'StateTransition',stateToId=f'0:{20+target}',duration=180)
                    self.condition(transition,target)
        for label,action,duration in actions:self.animation(art,label,f'0:{60+action}',duration,action)
        model=self.node(document,'ViewModel',defaultInstanceId='0:41',name='Companion',id='0:40')
        self.node(model,'ViewModelPropertyNumber',name='action',id='0:45')
        instance=self.node(model,'ViewModelInstance',exports='true',name='Default',id='0:41');self.node(instance,'ViewModelInstanceNumber',propertyValue=0,viewModelPropertyId='0:45')
        directory=ROOT/self.spec['id'];directory.mkdir(exist_ok=True)
        ET.indent(document,space='  ')
        (directory/'scene.rml').write_text(ET.tostring(document,encoding='unicode'),encoding='utf-8')
        (directory/'rive.yaml').write_text(f'name: {self.spec["id"]}\nlogging: true\n')
        return directory,source

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--cli',type=Path,default=DEFAULT_CLI);parser.add_argument('--only');args=parser.parse_args()
    specifications=json.loads((SOURCES/'rig-manifest.json').read_text())
    report=[]
    for spec in specifications:
        if args.only and spec['id']!=args.only:continue
        directory,source=Converter(spec).build()
        checks={}
        for name,command in [('verify',[str(directory),'--verify']),('inspect',['inspect',str(directory),'--summary']),('build',[str(directory),'--once'])]:
            result=subprocess.run([str(args.cli),*command],capture_output=True,text=True)
            checks[name]={'exit_code':result.returncode,'stdout':result.stdout,'stderr':result.stderr}
            (directory/f'{name}.txt').write_text(result.stdout+result.stderr,encoding='utf-8')
            if result.returncode:raise RuntimeError(result.stdout+result.stderr)
        report.append({'pet':spec['id'],'svg_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'checks':checks})
    (ROOT/'build-report.json').write_text(json.dumps(report,indent=2))
    print(json.dumps([{'pet':r['pet'],'verify':r['checks']['verify']['exit_code']} for r in report]))

if __name__=='__main__':main()
