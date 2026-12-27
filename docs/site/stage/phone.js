// A phone with the real app on it, and petals of clear glass around it. The petals are ray traced in their own
// shader: they bend the wallpaper and, where they pass in front of the phone, its screen. No extra render pass.
import * as THREE from "three";
import { WALL, STUDIO, PETAL, col, page, petalGeometry, petalUniforms, rnd, io } from "./kit.js";

const W = 1.5, H = W * 1688 / 780;
const rr = (w, h, r) => { const s = new THREE.Shape(), x = -w / 2, y = -h / 2; s.moveTo(x + r, y).lineTo(x + w - r, y).absarc(x + w - r, y + r, r, -Math.PI / 2, 0).lineTo(x + w, y + h - r).absarc(x + w - r, y + h - r, r, 0, Math.PI / 2).lineTo(x + r, y + h).absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI).lineTo(x, y + r).absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5); return s; };
const face = (w, h, r) => { const g = new THREE.ShapeGeometry(rr(w, h, r), 20), P = g.attributes.position, U = g.attributes.uv; for (let i = 0; i < P.count; i++) U.setXY(i, P.getX(i) / w + .5, P.getY(i) / h + .5); return g; };

export function phone() {
  const g = new THREE.Group(), metal = new THREE.MeshPhysicalMaterial({ color: "#d9b6c0", metalness: 1, roughness: .24 });
  const body = new THREE.Mesh(new THREE.ExtrudeGeometry(rr(W + .06, H + .06, .235), { depth: .10, bevelEnabled: true, bevelSize: .035, bevelThickness: .035, bevelSegments: 5, curveSegments: 20 }), metal); body.position.z = -.135;
  const bezel = new THREE.Mesh(face(W + .055, H + .055, .232), new THREE.MeshBasicMaterial({ color: "#120c12" })); bezel.position.z = .0012;
  const screenM = new THREE.MeshBasicMaterial({ toneMapped: false }), screen = new THREE.Mesh(face(W, H, .205), screenM); screen.position.z = .003;
  const sheet = new THREE.Mesh(face(W + .055, H + .055, .232), new THREE.MeshPhysicalMaterial({ color: "#000", roughness: .06, specularIntensity: .8, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, envMapIntensity: .5 })); sheet.position.z = .006;
  const eye = new THREE.Mesh(new THREE.CircleGeometry(.03, 24), new THREE.MeshBasicMaterial({ color: "#0b070b" })); eye.position.set(0, H / 2 - .085, .005);
  const btn = (y, h) => { const b = new THREE.Mesh(new THREE.CapsuleGeometry(.016, h, 4, 10), metal); b.position.set(W / 2 + .068, y, -.085); return b; };
  // The back: a pane of rose glass with the ring of the brand set into it.
  const back = new THREE.Group(); back.rotation.y = Math.PI; back.position.z = -.172;
  const glass = new THREE.Mesh(face(W + .05, H + .05, .23), new THREE.MeshPhysicalMaterial({ color: "#8f5a72", roughness: .16, metalness: .55, clearcoat: 1, clearcoatRoughness: .08 }));
  const isle = new THREE.Mesh(new THREE.ExtrudeGeometry(rr(.62, .62, .2), { depth: .03, bevelEnabled: true, bevelSize: .02, bevelThickness: .02, bevelSegments: 3 }), new THREE.MeshPhysicalMaterial({ color: "#a26c84", roughness: .12, metalness: .4, clearcoat: 1 })); isle.position.set(-W / 2 + .46, H / 2 - .46, .002);
  const dark = new THREE.MeshPhysicalMaterial({ color: "#1a1016", roughness: .08, clearcoat: 1 }), lens = (x, y) => { const m = new THREE.Mesh(new THREE.CylinderGeometry(.115, .115, .05, 36), dark); m.rotation.x = Math.PI / 2; m.position.set(isle.position.x + x, isle.position.y + y, .06); return m; };
  const mark = new THREE.Mesh(new THREE.TorusGeometry(.2, .022, 12, 60, Math.PI * 1.68), new THREE.MeshPhysicalMaterial({ color: "#ffe3ea", metalness: .6, roughness: .2 })); mark.rotation.z = .5; mark.position.set(0, -.1, .006);
  back.add(glass, isle, lens(-.13, .13), lens(.13, -.13), mark);
  g.add(body, bezel, screen, eye, sheet, btn(.62, .22), btn(.16, .36), back);
  return { group: g, W, H, metal, set map(t) { if (screenM.map !== t) { const first = !screenM.map; screenM.map = t; if (first) screenM.needsUpdate = true; } }, get map() { return screenM.map; } };
}

//            x     y     z    size turn
const SPOT = [[-1.18, -.10, .55, .95, .2], [1.30, 1.25, -.45, .80, 1.4], [1.12, -.62, .85, 1.12, 2.2], [-1.05, -1.45, .75, 1.0, 3.1], [-2.25, -.75, -.8, .78, 4.0], [2.25, .35, -.6, .86, 5.2], [.42, -1.78, .95, .74, 6.0], [-.55, 1.85, -.7, .70, .9], [2.6, -1.35, -.3, .8, 2.7], [-3.2, -1.95, -1.4, .9, 1.9], [-2.75, -1.45, -.9, .85, 5.7]];
const TINT = ["#ffc3d2", "#d9cdfb", "#ffb9cb", "#cbe9d6", "#ffd3bf", "#d5c9fa", "#ffc3d2", "#ffd3bf", "#cbe9d6", "#d9cdfb", "#ffc3d2"];
export function glassPetals(ph) {
  const n = SPOT.length, u = { ...page, ...petalUniforms(), uScreen: { value: null }, uPhoneM: { value: new THREE.Matrix4() }, uPhoneOn: { value: 0 }, uAlpha: { value: 1 } };
  const geo = petalGeometry(18, 24), A = new Float32Array(n * 4), B = new Float32Array(n * 4), rand = rnd(9);
  for (let i = 0; i < n; i++) { A.set([0, .10, 1, .36], i * 4); B.set([0, 0, rand(), -.5], i * 4); }
  geo.setAttribute("aA", new THREE.InstancedBufferAttribute(A, 4)); geo.setAttribute("aB", new THREE.InstancedBufferAttribute(B, 4));
  const mat = new THREE.ShaderMaterial({ side: THREE.DoubleSide, uniforms: u, transparent: true,
    vertexShader: `${PETAL} varying vec3 vN,vW,vTint;
      void main(){ vec2 Q=position.xy; float E=.012; vec3 p=petal(Q); vec3 dU=petal(Q+vec2(E,0.))-petal(Q-vec2(E,0.)), dV=petal(Q+vec2(0.,E))-petal(Q-vec2(0.,E));
        vT=Q.y; vU=Q.x; vSeed=aB.z; vOut=1.; vTint=instanceColor; mat3 R=mat3(instanceMatrix); vN=normalize(R*cross(dU,dV)); vec4 w=instanceMatrix*vec4(p,1.); vW=w.xyz; gl_Position=projectionMatrix*viewMatrix*w; }`,
    fragmentShader: `precision highp float; varying vec3 vN,vW,vTint; varying float vT,vU,vSeed; uniform sampler2D uScreen; uniform mat4 uPhoneM; uniform float uPhoneOn,uAlpha; uniform mat4 projectionMatrix;
      ${WALL} ${STUDIO}
      const vec2 HALF=vec2(${(W / 2).toFixed(4)},${(H / 2).toFixed(4)});
      vec3 seen(vec3 P, vec3 D){ if(uPhoneOn>.5){ vec3 o=(uPhoneM*vec4(P,1.)).xyz, d=mat3(uPhoneM)*D; float k=-o.z/d.z; if(k>0.&&d.z<0.){ vec2 h=o.xy+d.xy*k; vec2 q=abs(h)-HALF+.2; float e=length(max(q,0.))+min(max(q.x,q.y),0.)-.2; if(e<.03){ vec3 s=pow(texture2D(uScreen,h/HALF*.5+.5).rgb,vec3(2.2)); return mix(s,vec3(.012,.007,.011),smoothstep(-.004,.004,e)); } } }
        vec3 F=P+D*((-2.6-P.z)/min(D.z,-.08)); vec4 c=projectionMatrix*viewMatrix*vec4(F,1.); vec2 p=c.xy/c.w*.5; p.x*=uAspect; return pageColour(p); }
      void main(){ vec3 V=normalize(vW-cameraPosition), N=normalize(vN); if(dot(N,V)>0.) N=-N; float cs=-dot(N,V), F=.045+.955*pow(1.-cs,5.);
        float edge=max(smoothstep(.72,1.,abs(vU)),smoothstep(.86,1.,vT)); float thick=mix(.35,1.25,1.-abs(vU))*(1.-.55*vT)+edge*.5;
        vec3 a=refract(V,N,1./1.118), b=refract(V,N,1./1.125), c=refract(V,N,1./1.132); vec3 s=vec3(seen(vW,a).r,seen(vW,b).g,seen(vW,c).b);
        vec3 ab=(1.-vTint)*vec3(1.55); vec3 col=s*exp(-ab*(.55+thick*(.65+.9*(1.-cs))));
        col+=vTint*vTint*mix(.10,.17,uNight)*pow(1.-cs*.8,1.5); vec3 rf=studio(reflect(V,N)); col=mix(col,rf*mix(vec3(1.),vTint,.35),F*.85); col+=rf*.028;
        float vein=.5+.5*sin(vU*34.+sin(vT*7.+vSeed*20.)*1.2); col*=mix(1.,.965,vein*smoothstep(.1,.5,vT)); col+=vec3(1.,.97,.98)*edge*.13*smoothstep(.2,.9,cs);
        gl_FragColor=vec4(col,uAlpha);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }` });
  const m = new THREE.InstancedMesh(geo, mat, n); m.frustumCulled = false; m.renderOrder = 3; for (let i = 0; i < n; i++) m.setColorAt(i, col(TINT[i]));
  const M = new THREE.Matrix4(), V = new THREE.Vector3(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), E = new THREE.Euler();
  // born 0..1: they come out of the heart of the flower; rise: how far the scroll has carried them
  function place({ born, rise, t, x: cx, y: cy, k, px }) {
    for (let i = 0; i < n; i++) {
      const [x, y, zz, s, a] = SPOT[i], b = io(born * 1.35 - (i % 4) * .1), f = rise * (1.1 + zz * .7);
      V.set(cx + x * k * b + px * .1 * (1 + zz), cy + (y + f) * b * (k < 1 ? .82 : 1) + .07 * Math.sin(t * .6 + a * 3), lerpz(zz, b)); E.set(a * 1.3 + rise * 1.5 + (1 - b) * 3 + .15 * Math.sin(t * .4 + a), a * 2.1 + rise * 1.1, a * .9 + .2 * Math.sin(t * .35 + a)); S.setScalar(Math.max(.001, s * b * (k < 1 ? .58 : 1)));
      M.compose(V, Q.setFromEuler(E), S); m.setMatrixAt(i, M);
    }
    m.instanceMatrix.needsUpdate = true;
  }
  const lerpz = (z, b) => -1.2 + (z + 1.2) * b;
  return { mesh: m, u, place, look() { u.uPhoneM.value.copy(ph.group.matrixWorld).invert(); u.uScreen.value = ph.map; u.uPhoneOn.value = ph.map && ph.group.visible ? 1 : 0; } };
}
