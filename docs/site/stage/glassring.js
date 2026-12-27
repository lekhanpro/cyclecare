// A solid glass ring with beads inside, ray traced in the fragment shader of an ordinary torus mesh.
// No transmission pass, no textures: ray -> refract in -> beads (sphere test) -> refract out per colour -> page or studio.
import * as THREE from "three";
import { WALL, STUDIO, col, page } from "./kit.js";
export function glassRing({ R, r, beads = 28, beadR, colours, tints, quality = 2, segs = [40, 160] }) {
  const u = { uCam: { value: new THREE.Vector3() }, ...page, uAlpha: { value: 1 }, uO: { value: new THREE.Vector4(0, 0, 0, 1) }, uToday: { value: 0 }, uTurn: { value: 0 }, uVP: { value: new THREE.Matrix4() }, uM: { value: new THREE.Matrix3() }, uPx: { value: .004 },
    uCol: { value: colours.map(col) }, uTint: { value: tints.map(col) } };
  const m = new THREE.ShaderMaterial({ uniforms: u, transparent: true, defines: { STEPS: quality > 1 ? 12 : 8, DISP: quality > 1 ? 1 : 0, NB: beads },
    vertexShader: 'varying vec3 vP; void main(){ vP=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
    fragmentShader: `precision highp float; varying vec3 vP; uniform vec3 uCam,uCol[NB],uTint[4]; uniform vec4 uO; uniform float uToday,uTurn,uPx,uAlpha; uniform mat4 uVP; uniform mat3 uM;
    const float R=${R.toFixed(4)}, r=${r.toFixed(4)}, BR=${beadR.toFixed(4)}, TAU=6.2831853;
    ${WALL}
    ${STUDIO}
    float sdT(vec3 p){ vec2 q=vec2(length(p.xy)-R,p.z); return length(q)-r; }
    vec3 nT(vec3 p){ vec3 c=vec3(normalize(p.xy)*R,0.); return normalize(p-c); }
    vec3 behind(vec3 P, vec3 D){ // where the leaving ray meets the page
      vec3 w=uM*D, W=uM*P*uO.w+uO.xyz; float k=(-2.4-W.z)/min(w.z,-.06); vec4 s=uVP*vec4(W+w*min(k,9.),1.); vec2 q=s.xy/s.w*.5; q.x*=uAspect;
      vec3 a=pageColour(q); return mix(studio(w),a,smoothstep(-.10,-.80,w.z)); }
    vec3 bead(vec3 p, vec3 n, vec3 d, vec3 base, float now){ vec3 N=uM*n, V=uM*d, L=normalize(vec3(-.55,.70,.52)); float l=dot(N,L);
      vec3 c=base*(.34+.95*smoothstep(-.45,1.,l)); c+=base*base*vec3(1.,.72,.72)*.30*smoothstep(.9,-.6,l)*(.6+.4*N.y*-1.);          // light that has soaked through
      float f=pow(1.-max(0.,-dot(N,V)),4.); vec3 rf=studio(reflect(V,N)); c+=rf*(.035+.30*f);
      vec3 pearl=.5+.5*cos(TAU*(vec3(0.,.33,.67)+dot(N,V)*.9)); c+=pearl*.05*(1.+2.*now); return c; }
    void main(){
      vec3 d=normalize(vP-uCam), n=nT(vP); float cs=max(0.,-dot(d,n)); float F=.04+.96*pow(1.-cs,5.);
      vec3 refl=studio(uM*reflect(d,n)); vec3 t=refract(d,n,1./1.46), p=vP-n*.002;
      // march inside the glass to the far wall
      float s=.03; for(int i=0;i<STEPS;i++){ float h=-sdT(p+t*s); if(h<.0012) break; s+=h; }
      float an=atan(vP.y,vP.x); float ph=(TAU*.25-an-uTurn)/TAU; ph=fract(ph); // 0..1 through the cycle, clockwise from the top
      // nearest beads
      float hit=1e5, cov=0.; vec3 hn=vec3(0.), hc=vec3(1.); float now=0.;
      float base=floor(ph*float(NB));
      for(int k=-2;k<=2;k++){ float j=mod(base+float(k)+float(NB),float(NB)); float a=TAU*.25-uTurn-(j+.5)/float(NB)*TAU; vec3 c=vec3(cos(a),sin(a),0.)*R;
        float today=1.-smoothstep(.0,1.,abs(j+.5-uToday)); float br=BR*(1.+.24*today); vec3 g=normalize(vec3(-c.y,c.x,0.)); const float SQ=1.42; vec3 o0=p-c, o=mix(o0*SQ,o0,0.)+g*dot(o0,g)*(1.-SQ), td=t*SQ+g*dot(t,g)*(1.-SQ); float tl=length(td); td/=tl; float b=dot(o,td), q=dot(o,o)-b*b; float e=br-sqrt(q); 
        float cv=smoothstep(-uPx,uPx,e); if(cv>0.){ float zz=-b-sqrt(max(0.,br*br-q)), z=zz/tl; if(z<hit && z>-.01){ hit=z; cov=cv; hn=normalize(o+td*zz); hn=normalize(hn*SQ+g*dot(hn,g)*(1.-SQ)); int ji=int(j+.5); hc=mix(uCol[ji],vec3(1.,.955,.93),today*.9); now=today; } } }
      float len=cov>.5?hit:s;
      // each quarter of the cycle stains the glass very slightly
      float g=ph*4.; int i0=int(mod(floor(g),4.)), i1=int(mod(floor(g)+1.,4.)); vec3 tint=mix(uTint[i0],uTint[i1],smoothstep(.55,1.,fract(g)));
      vec3 inside; { vec3 e=p+t*s, m=-nT(e); 
        #if DISP==1
        vec3 a=refract(t,m,1.425), b=refract(t,m,1.46), c=refract(t,m,1.50);
        #else
        vec3 b=refract(t,m,1.46), a=b, c=b;
        #endif
        vec3 back=reflect(t,m); bool tir=dot(b,b)<.01; 
        if(tir) inside=mix(studio(uM*back),vec3(.93,.80,.86),.35)*.9; else { inside=behind(e,b);
        #if DISP==1
        if(dot(a,a)>.01) inside.r=behind(e,a).r; if(dot(c,c)>.01) inside.b=behind(e,c).b;
        #endif
        float Fi=.04+.96*pow(1.-max(0.,-dot(b,-m)*-1.),5.); inside=mix(inside,studio(uM*back),clamp(Fi,0.,1.)*.6); } }
      if(cov>0.) inside=mix(inside,bead(p+t*hit,hn,t,hc,now),cov);
      vec3 c=inside*exp(-(1.-tint)*len*2.6); c=mix(c,refl,F); c*=mix(1.,.80,smoothstep(.42,.12,cs)*(1.-smoothstep(.12,.0,cs)));
      gl_FragColor=vec4(c,uAlpha);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }` });
  const mesh = new THREE.Mesh(new THREE.TorusGeometry(R, r, ...segs), m); const inv = new THREE.Matrix4(), R4 = new THREE.Matrix4(), pos = new THREE.Vector3(), sc = new THREE.Vector3(), rot = new THREE.Quaternion();
  mesh.onBeforeRender = (_, __, cam) => { inv.copy(mesh.matrixWorld).invert(); u.uCam.value.copy(cam.position).applyMatrix4(inv); mesh.matrixWorld.decompose(pos, rot, sc); u.uM.value.setFromMatrix4(R4.makeRotationFromQuaternion(rot)); u.uO.value.set(pos.x, pos.y, pos.z, sc.x); u.uVP.value.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); };
  return { mesh, u };
}
