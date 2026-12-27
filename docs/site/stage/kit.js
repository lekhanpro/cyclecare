// Shared by every object on the stage: the wallpaper, the studio light, the petals.
import * as THREE from "three";
export const col = (h) => new THREE.Color(h);
export const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), lerp = (a, b, t) => a + (b - a) * t;
export const part = (t, a, b) => clamp((t - a) / (b - a));
export const io = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
export const out = (t) => 1 - (1 - clamp(t)) ** 3;
export const rnd = (seed) => { let s = seed >>> 0; return () => ((s = Math.imul(s ^ (s >>> 15), 2246822519) ^ Math.imul(s ^ (s >>> 13), 3266489917)) >>> 0) / 4294967296; };

// The page's wallpaper is one small picture. The page shows it; the glass bends it.
export const page = { uWall: { value: null }, uAspect: { value: 1 }, uNight: { value: 0 } };
export const WALL = `
  uniform sampler2D uWall; uniform float uAspect, uNight;
  vec3 pageColour(vec2 p){ vec2 q=vec2(p.x/uAspect,p.y)+.5; q=1.-abs(1.-abs(q)); return pow(texture2D(uWall,q).rgb,vec3(2.2)); }`;

// A photographer's light tent as a formula: pale walls, white cards that shine, plum cards that draw the edges.
export const STUDIO = `
  float card(vec3 d, vec3 c, float w, float h, float roll, float soft){ vec3 n=normalize(c), a=normalize(cross(vec3(0.,1.,.001),n)), b=cross(n,a);
    float k=dot(d,n); if(k<.05) return 0.; vec2 q=vec2(dot(d,a),dot(d,b))/k; float cs=cos(roll),sn=sin(roll); q=mat2(cs,sn,-sn,cs)*q; q=abs(q)-vec2(w,h); return smoothstep(soft,-soft,q.x)*smoothstep(soft,-soft,q.y); }
  vec3 studio(vec3 d){ float y=d.y*.5+.5; vec3 c=mix(vec3(.60,.36,.44),vec3(.80,.72,.86),smoothstep(.05,.6,y)); c=mix(c,vec3(1.,.96,.95),smoothstep(.5,1.,y));
    c=mix(c,vec3(.20,.05,.12),.85*smoothstep(.45,.95,abs(d.x))*smoothstep(.7,-.2,d.y)); c=mix(c,vec3(.42,.20,.36),.7*smoothstep(.75,.2,abs(d.z))*smoothstep(.5,-.1,abs(d.y)-.25));
    c*=mix(1.,.62,uNight);
    c+=vec3(1.,.985,.97)*7.*card(d,vec3(-.62,.72,.55),.34,.42,.25,.05);
    c+=vec3(1.,.93,.90)*3.6*card(d,vec3(.95,.20,.42),.07,.95,.12,.03);
    c+=vec3(.90,.86,1.)*3.*card(d,vec3(.2,.55,-1.),1.1,.09,0.,.05);
    c+=vec3(1.,.70,.62)*1.1*card(d,vec3(.1,-1.,.35),.8,.5,0.,.35); return c; }`;

export function studioEnv(renderer) {
  const s = new THREE.Scene();
  const card = (c, k, w, h, x, y, z) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ color: col(c).multiplyScalar(k), side: THREE.DoubleSide })); m.position.set(x, y, z); m.lookAt(0, 0, 0); s.add(m); };
  s.add(new THREE.Mesh(new THREE.SphereGeometry(20, 32, 16), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false,
    vertexShader: "varying vec3 d; void main(){ d=normalize(position); gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }",
    fragmentShader: "varying vec3 d; void main(){ float y=d.y*.5+.5; vec3 c=mix(vec3(.62,.40,.46),vec3(.80,.70,.80),smoothstep(.1,.6,y)); c=mix(c,vec3(1.0,.95,.93),smoothstep(.55,1.,y)); gl_FragColor=vec4(c*.75,1.); }" })));
  card("#ffffff", 11, 7, 7, -7, 9, 6); card("#fff1ea", 6, 1.6, 12, 11, 2, 4); card("#efe6ff", 5, 10, 1.4, 0, 3, -12); card("#ffd9cf", 2.2, 12, 5, 2, -11, 3);
  card("#4a2536", .5, 3, 14, -13, 0, -1); card("#3d2b52", .5, 3, 14, 13, -1, -5); card("#4a2536", .5, 12, 1.6, 0, -6, -11);
  const p = new THREE.PMREMGenerator(renderer), t = p.fromScene(s, .012, .1, 60).texture; p.dispose(); return t;
}

// The wall, with the soft shadows of what stands in front of it.
export function wall() {
  const u = { ...page, uRing: { value: new THREE.Vector4(0, 0, 1, 1) }, uRot: { value: 0 }, uRingK: { value: 0 }, uPhone: { value: new THREE.Vector4(0, 0, 1, 1) }, uPhoneK: { value: 0 }, uDome: { value: new THREE.Vector3(0, 0, 1) }, uDomeK: { value: 0 }, uPuff: { value: new THREE.Vector3(0, 0, 1) }, uPuffK: { value: 0 } };
  const m = new THREE.ShaderMaterial({ depthWrite: false, depthTest: false, toneMapped: false, uniforms: u,
    vertexShader: "varying vec2 v; void main(){ v=uv; gl_Position=vec4(position.xy,1.,1.); }",
    fragmentShader: `varying vec2 v; uniform vec4 uRing,uPhone; uniform vec3 uDome,uPuff; uniform float uRot,uRingK,uPhoneK,uDomeK,uPuffK; ${WALL}
      float hash(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
      float rb(vec2 q, vec2 b, float r){ q=abs(q)-b+r; return length(max(q,0.))+min(max(q.x,q.y),0.)-r; }
      void main(){ vec2 p=vec2((v.x-.5)*uAspect,v.y-.5); vec3 c=pageColour(p);
        if(uRingK>.001){ vec2 d=p-uRing.xy-vec2(.014,-.055); float cs=cos(uRot),sn=sin(uRot); d=vec2(d.x*cs+d.y*sn,-d.x*sn+d.y*cs)/uRing.zw; float k=length(d);
          float sh=exp(-pow((k-1.02)/.17,2.)); c*=mix(vec3(1.),vec3(.74,.58,.68),.62*sh*uRingK); float ca=exp(-pow((k-.80)/.045,2.))*(.55+.45*sin(atan(d.y,d.x)*3.+1.)); c+=vec3(1.,.72,.62)*ca*.11*uRingK*mix(1.,.35,uNight);
          c*=mix(vec3(1.),vec3(.82,.66,.76),.6*exp(-k*k*4.5)*uRingK); }
        if(uPuffK>.001){ vec2 d=(p-uPuff.xy)/uPuff.z; c*=mix(vec3(1.),vec3(.78,.60,.72),.62*uPuffK*exp(-pow(dot(d,d),1.2)*.95)); }
        if(uPhoneK>.001){ float s=uPhone.w; float d=rb(p-uPhone.xy-vec2(.03,-.05)*s,uPhone.z*vec2(1.,0.)+vec2(0.,s*.38),.05*s)/s; c*=mix(vec3(1.),vec3(.66,.48,.62),.66*uPhoneK*exp(-max(d,0.)*max(d,0.)*90.)); d=rb(p-uPhone.xy-vec2(.09,-.11)*s,uPhone.z*vec2(1.,0.)+vec2(0.,s*.38),.05*s)/s; c*=mix(vec3(1.),vec3(.82,.70,.84),.6*uPhoneK*exp(-max(d,0.)*max(d,0.)*16.)); }
        if(uDomeK>.001){ vec2 d=(p-uDome.xy)/vec2(.46,.075)/uDome.z; c*=mix(vec3(1.),vec3(.62,.44,.56),.72*uDomeK*exp(-dot(d,d)*1.3)); }
        gl_FragColor=vec4(c,1.);
        #include <colorspace_fragment>
        gl_FragColor.rgb+=(hash(gl_FragCoord.xy)-.5)/200.; }` });
  const q = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), m); q.frustumCulled = false; q.renderOrder = -10; return { mesh: q, u };
}

// One petal as a formula: u across (-1..1), t along (0..1). uOpen opens it, uDroop lets it hang, uFly takes it off.
export const PETAL = `
  attribute vec4 aA; attribute vec4 aB;
  uniform float uOpen, uTime, uDroop, uFly;
  varying float vT; varying float vU; varying float vSeed; varying float vOut;
  float opened(){ float o=clamp((uOpen*1.55-aB.y*.55),0.,1.); return o*o*(3.-2.*o); }
  vec3 petal(vec2 q){
    float u=q.x, t=q.y, o=opened(), dr=uDroop*(1.-aB.y)*(.75+.5*fract(aB.z*5.1));
    float tilt=mix(aA.x,aA.y,o)+.022*sin(uTime*.9+aB.z*6.28)+dr*.62;
    float tip=max(0.,(t-.50)/.50), w=aA.w*mix(.16,1.,smoothstep(0.,.66,t))*sqrt(max(1e-4,1.-pow(tip,2.4)));
    float cup=mix(1.55,.55,o)*(1.-.35*t)+dr*.5; float a=u*cup, rad=w/cup; float x=sin(a)*rad, dish=(1.-cos(a))*rad;
    float wave=.030*sin(u*5.+aB.z*17.)*smoothstep(.45,.85,t)*(1.-pow(t,6.))*o+.010*sin(t*9.+aB.z*9.)*o;
    float bend=mix(-.55,.62+.35*fract(aB.z*7.3),o)+dr*.8; float ph=tilt+bend*(t-.25), L=aA.z*t;
    vec3 p=vec3(x, L*cos(ph), L*sin(ph)), n=vec3(0.,-sin(ph),cos(ph)); p-=n*(dish-wave); p.z+=.05; p.y+=aB.w;
    if(uFly>0.){ float f=uFly*(.75+.7*fract(aB.z*3.7)), r=f*(1.6+2.4*fract(aB.z*9.1)), cr=cos(r), sr=sin(r); vec3 m=vec3(0.,aA.z*.5*cos(aA.y),aA.z*.5*sin(aA.y)); p-=m; p=vec3(p.x*cr+p.y*sr,-p.x*sr+p.y*cr,p.z); p=vec3(p.x,p.y*cr+p.z*sr*.6,-p.y*sr*.6+p.z*cr); p+=m; p.z+=f*(1.9+1.3*fract(aB.z*6.3)); p.y+=f*f*(1.2+2.2*fract(aB.z*2.9)); }
    float s=sin(aB.x),c=cos(aB.x); return vec3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c);
  }`;
const NORMAL = `vec2 Q=vec2(position.x,position.y); vec3 P0=petal(Q); float E=.012;
  vec3 dU=petal(Q+vec2(E,0.))-petal(Q-vec2(E,0.)), dV=petal(Q+vec2(0.,E))-petal(Q-vec2(0.,E)); vec3 objectNormal=normalize(cross(dU,dV)+vec3(1e-6)); vT=position.y; vU=position.x; vSeed=aB.z; vOut=1.-aB.y;`;
export const petalUniforms = () => ({ uOpen: { value: 1 }, uTime: { value: 0 }, uDroop: { value: 0 }, uFly: { value: 0 } });
export function petalMaterial(params, u, { depth = false, glow = .55, deep = "vec3(.80,.34,.48)" } = {}) {
  const m = depth ? new THREE.MeshDepthMaterial({ side: THREE.DoubleSide }) : new THREE.MeshPhysicalMaterial({ side: THREE.DoubleSide, roughness: .62, sheen: .6, sheenRoughness: .45, sheenColor: col("#ffe3ea"), ...params });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, u);
    s.vertexShader = PETAL + "\n" + s.vertexShader.replace("#include <beginnormal_vertex>", NORMAL)
      .replace("#include <begin_vertex>", depth ? "vec3 transformed=petal(position.xy); vT=0.;vU=0.;vSeed=0.;vOut=0.;" : "vec3 transformed=P0;");
    if (!depth) s.fragmentShader = `#define DEEP ${deep}\nuniform float uDroop;varying float vT; varying float vU; varying float vSeed; varying float vOut;\n` + s.fragmentShader
      .replace("#include <color_fragment>", `#include <color_fragment>
        float vein=.5+.5*sin(vU*46.+sin(vT*7.+vSeed*20.)*1.4); diffuseColor.rgb*=mix(.965,1.01,vein*smoothstep(.05,.4,vT));
        vec3 deep=diffuseColor.rgb*DEEP; diffuseColor.rgb=mix(deep,diffuseColor.rgb,smoothstep(-.05,.46+.30*vOut,vT));
        diffuseColor.rgb=mix(diffuseColor.rgb,vec3(1.,.93,.92),.42*smoothstep(.60,1.,vT)+.16*smoothstep(.95,1.,abs(vU)));
        diffuseColor.rgb=mix(diffuseColor.rgb,diffuseColor.rgb*vec3(.93,.74,.80),uDroop*smoothstep(.3,1.,vT)*vOut);`)
      .replace("#include <lights_fragment_end>", `#include <lights_fragment_end>
        #if NUM_DIR_LIGHTS > 0
        float back=saturate(dot(-normal,directionalLights[0].direction)*.8+.2); reflectedLight.directDiffuse+=diffuseColor.rgb*diffuseColor.rgb*directionalLights[0].color*back*${glow.toFixed(2)}*RECIPROCAL_PI;
        #endif`);
  };
  return m;
}
export function petalGeometry(nx = 14, ny = 20) {
  const g = new THREE.PlaneGeometry(2, 1, nx, ny); g.translate(0, .5, 0); g.deleteAttribute("uv");
  const P = g.attributes.position; for (let i = 0; i < P.count; i++) P.setY(i, 1 - Math.pow(1 - P.getY(i), 1.7)); return g;
}
// Petals on the golden angle, so none hides behind another.
export function flower(n, uniforms, colourAt, scale) {
  const g = new THREE.InstancedBufferGeometry().copy(petalGeometry()); g.instanceCount = n;
  const A = new Float32Array(n * 4), B = new Float32Array(n * 4), K = new Float32Array(n * 3), c = new THREE.Color();
  for (let i = 0; i < n; i++) {
    const f = i / (n - 1);
    A.set([.02 + .12 * f, .40 + 1.02 * f ** .8, (.52 + .62 * f ** .75) * scale, (.17 + .20 * f ** .7) * scale], i * 4);
    B.set([i * 2.399963, 1 - f, (i * .61803) % 1, (.12 - .24 * f) * scale], i * 4); colourAt(i, f, c); K.set([c.r, c.g, c.b], i * 3);
  }
  g.setAttribute("aA", new THREE.InstancedBufferAttribute(A, 4)); g.setAttribute("aB", new THREE.InstancedBufferAttribute(B, 4)); g.setAttribute("color", new THREE.InstancedBufferAttribute(K, 3));
  const m = new THREE.Mesh(g, petalMaterial({ vertexColors: true }, uniforms)); m.frustumCulled = false; m.castShadow = m.receiveShadow = true; m.customDepthMaterial = petalMaterial({}, uniforms, { depth: true });
  const k = 42, st = new THREE.InstancedMesh(new THREE.SphereGeometry(.026 * scale, 10, 8), new THREE.MeshPhysicalMaterial({ color: "#E9B25E", roughness: .5, sheen: .5 }), k), M = new THREE.Matrix4();
  for (let i = 0; i < k; i++) { const r = .021 * Math.sqrt(i) * scale, a = i * 2.399963; M.makeTranslation(Math.cos(a) * r, (.16 - .9 * r * r / scale) * scale, Math.sin(a) * r); st.setMatrixAt(i, M); }
  const grp = new THREE.Group(); grp.add(m, st); grp.stamens = st; return grp;
}
