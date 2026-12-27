// The end of the page: the ring lies down, and inside it, under a glass dome, one plant grows for each day.
import * as THREE from "three";
import { WALL, STUDIO, col, page, petalGeometry, petalMaterial, petalUniforms, rnd } from "./kit.js";
const N = 28;
const KINDS = [{ n: 9, len: .175, w: .036, tilt: 1.30, c: ["#FFF1E8", "#F9D9DE"] }, { n: 6, len: .20, w: .085, tilt: .42, c: ["#E58FA8", "#D9708F"] }, { n: 12, len: .165, w: .060, tilt: .95, c: ["#F2AFC0", "#F7C9C4"] }, { n: 5, len: .15, w: .062, tilt: 1.05, c: ["#A896D6", "#8F7CC6"] }];
const hill = (x, z) => { const r2 = x * x + z * z; return .30 * Math.exp(-r2 * 1.1) - .035 + .035 * Math.sin(x * 4 + 1) * Math.cos(z * 3.6) * Math.max(0, 1 - r2); };
const grow = (x) => { x = Math.min(1, Math.max(0, x)); return 1 - (1 - x) ** 3 * (1 + 1.6 * x * (1 - x)); };

export function garden() {
  const g = new THREE.Group(), rand = rnd(21), uP = petalUniforms();
  const clay = (c, o = {}) => new THREE.MeshPhysicalMaterial({ color: col(c), roughness: .74, sheen: .5, sheenRoughness: .5, sheenColor: col("#ffe9ee"), ...o });
  const n = new THREE.RingGeometry(0, 1.2, 64, 20); n.rotateX(-Math.PI / 2); { const P = n.attributes.position; for (let i = 0; i < P.count; i++) P.setY(i, hill(P.getX(i), P.getZ(i))); n.computeVertexNormals();
    const C = new Float32Array(P.count * 3), a = col("#5f8263"), b = col("#86a476"), e = col("#4c6a58"), c = new THREE.Color(); for (let i = 0; i < P.count; i++) { const x = P.getX(i), z = P.getZ(i), r = Math.hypot(x, z) / 1.2; c.copy(a).lerp(b, .5 + .5 * Math.sin(x * 5.1 + 2 * Math.sin(z * 4.3)) * Math.cos(z * 5.7 + x)).lerp(e, r ** 5 * .8); C.set([c.r, c.g, c.b], i * 3); } n.setAttribute("color", new THREE.BufferAttribute(C, 3)); }
  const ground = new THREE.Mesh(n, clay("#ffffff", { vertexColors: true, sheen: .2 })); ground.receiveShadow = true;
  // Grass: short bent blades, thicker towards the rim, standing still so they cost nothing to move
  { const N2 = 1500, bg = new THREE.PlaneGeometry(1, 1, 1, 3); bg.translate(0, .5, 0); const P = bg.attributes.position; for (let i = 0; i < P.count; i++) { const y = P.getY(i); P.setXYZ(i, P.getX(i) * (1 - y * .92), y, y * y * .55); } bg.computeVertexNormals();
    const grass = new THREE.InstancedMesh(bg, clay("#ffffff", { side: THREE.DoubleSide, sheen: 0, roughness: .8 }), N2), m = new THREE.Matrix4(), q = new THREE.Quaternion(), o = new THREE.Euler(), v = new THREE.Vector3(), s = new THREE.Vector3(), c = new THREE.Color(), c1 = col("#6d9468"), c2 = col("#a9c48f"), c3 = col("#54786a");
    for (let i = 0; i < N2; i++) { const r = 1.17 * Math.sqrt((i + .5) / N2), a = i * 2.399963 + (rand() - .5) * .5, x = Math.cos(a) * r, z = Math.sin(a) * r, tuft = .5 + .5 * Math.sin(x * 9 + 3 * Math.sin(z * 7)); v.set(x, hill(x, z) - .006, z); o.set((rand() - .5) * .5, rand() * 6.28, (rand() - .5) * .5); const h = .035 + .085 * tuft * (.5 + rand()); s.set(.011 + .010 * rand(), h, h); m.compose(v, q.setFromEuler(o), s); grass.setMatrixAt(i, m); grass.setColorAt(i, c.copy(c1).lerp(rand() > .5 ? c2 : c3, rand() * .8)); }
    grass.receiveShadow = true; grass.frustumCulled = false; g.add(grass); }
  const rim = new THREE.Mesh(new THREE.CylinderGeometry(1.2, 1.14, .15, 72, 1, true), clay("#9a7f86")); rim.position.y = -.11; const under = new THREE.Mesh(new THREE.CircleGeometry(1.14, 64), clay("#8a6d77")); under.rotation.x = Math.PI / 2; under.position.y = -.185; g.add(ground, rim, under);
  const plants = []; let total = 0;
  for (let i = 0; i < N; i++) {
    const r = .12 + .76 * Math.sqrt((i + .4) / N), a = i * 2.399963 + .4, x = Math.cos(a) * r * .97, z = Math.sin(a) * r * .97, k = i === 0 ? KINDS[2] : KINDS[[0, 1, 2, 3, 0, 2, 1][i % 7]];
    const h = (.98 - .55 * r) * (.75 + .5 * rand()), lean = [z * .16 + (rand() - .5) * .16, -x * .16 + (rand() - .5) * .16]; plants.push({ x, z, y: hill(x, z) - .01, h, lean, k, s: i === 0 ? 1.95 : 1.3 + .45 * rand(), rot: rand() * 6.28, first: total }); total += k.n + 2;
  }
  const pg = petalGeometry(6, 10), A = new Float32Array(total * 4), B = new Float32Array(total * 4), petals = new THREE.InstancedMesh(pg, null, total), c = new THREE.Color();
  plants.forEach((p, i) => { const k = p.k; for (let j = 0; j < k.n + 2; j++) { const id = p.first + j;
    if (j >= k.n) { A.set([.5, .95, .26 + .10 * rand(), .046], id * 4); B.set([p.rot + (j - k.n) * 2.7, 0, rand(), 0], id * 4); c.set(rand() > .5 ? "#7FA088" : "#94B08C"); }
    else { const inner = k.n === 12 && j < 5; A.set([.05, k.tilt * (inner ? .5 : 1) + (j % 2) * .07, k.len * (inner ? .75 : 1), k.w], id * 4); B.set([inner ? j / 5 * 6.283 + .4 : (j - (k.n === 12 ? 5 : 0)) / (k.n === 12 ? 7 : k.n) * 6.283, 0, (j * .618 + i * .37) % 1, 0], id * 4); c.set(k.c[0]).lerp(new THREE.Color(k.c[1]), rand()); }
    petals.setColorAt(id, c); } });
  pg.setAttribute("aA", new THREE.InstancedBufferAttribute(A, 4)); pg.setAttribute("aB", new THREE.InstancedBufferAttribute(B, 4));
  petals.material = petalMaterial({}, uP, { deep: "vec3(.84,.60,.64)", glow: .7 }); petals.customDepthMaterial = petalMaterial({}, uP, { depth: true });
  const sg = new THREE.CylinderGeometry(.0085, .013, 1, 6, 4, true); sg.translate(0, .5, 0); const stems = new THREE.InstancedMesh(sg, clay("#7C9B80"), N), hearts = new THREE.InstancedMesh(new THREE.SphereGeometry(.030, 12, 8), clay("#EDBE73"), N);
  for (const o of [petals, stems, hearts]) { o.castShadow = o.receiveShadow = true; o.frustumCulled = false; g.add(o); }
  // The dome: bends the wallpaper where the glass is seen edge on, and catches one long curved light.
  const pts = []; for (let i = 0; i <= 40; i++) { const a = i / 40 * Math.PI / 2; pts.push(new THREE.Vector2(Math.max(1e-4, Math.cos(a) * 1.2), .72 + Math.sin(a) * 1.22)); } pts.unshift(new THREE.Vector2(1.2, -.03), new THREE.Vector2(1.2, .3));
  const dome = (side, k) => new THREE.ShaderMaterial({ side, transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, uniforms: { ...page, uK: { value: k } },
    vertexShader: "varying vec3 n,w; varying vec4 s; void main(){ vec4 p=modelMatrix*vec4(position,1.); w=p.xyz; n=normalize(mat3(modelMatrix)*normal); s=projectionMatrix*viewMatrix*p; gl_Position=s; }",
    fragmentShader: `varying vec3 n,w; varying vec4 s; uniform float uK; ${WALL} ${STUDIO}
      void main(){ vec3 V=normalize(w-cameraPosition),N=normalize(n)*(gl_FrontFacing?1.:-1.); float cs=abs(dot(N,V)), f=pow(1.-cs,3.); vec3 d=reflect(V,N); vec3 vn=normalize((viewMatrix*vec4(N,0.)).xyz);
        vec2 p=s.xy/s.w*.5; p.x*=uAspect; vec3 bent=pageColour(p-vn.xy*(.10+.22*f)); float a=smoothstep(.06,1.,f)*mix(.62,.5,uNight)*uK; vec3 tint=mix(vec3(.62,.36,.52),vec3(3.2,2.1,3.0),uNight);
        float line=smoothstep(.05,.0,abs(d.x*.80+d.z*.18+.56))*smoothstep(-.15,.35,d.y)*smoothstep(.97,.70,d.y), thin=smoothstep(.022,.0,abs(d.x-.86))*smoothstep(-.2,.2,d.y)*smoothstep(.8,.35,d.y);
        float hi=(line*.62+thin*.5)*uK+smoothstep(.86,1.,f)*.35*uK; vec3 irid=.5+.5*cos(6.283*(vec3(0.,.33,.67)+f*1.2)); vec3 body=pow(bent*tint+irid*.05,vec3(1./2.2)); float A=clamp(a+hi,0.,1.);
        gl_FragColor=vec4(mix(body,vec3(1.,.985,.98),hi/max(A,1e-3))*A,A);
      }` });
  const dg = new THREE.LatheGeometry(pts, 112), inner = new THREE.Mesh(dg, dome(THREE.BackSide, .5)), outer = new THREE.Mesh(dg, dome(THREE.FrontSide, 1)); inner.renderOrder = 5; outer.renderOrder = 6; g.add(inner, outer);
  const knob = new THREE.Mesh(new THREE.SphereGeometry(.075, 28, 18), new THREE.MeshPhysicalMaterial({ color: "#f6d6de", roughness: .08, clearcoat: 1 })); knob.position.y = 2.0; g.add(knob);
  const M = new THREE.Matrix4(), M2 = new THREE.Matrix4(), V = new THREE.Vector3(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), O = new THREE.Euler(), top = new THREE.Vector3(), Qr = new THREE.Quaternion();
  function update(p, t) {
    uP.uTime.value = t;
    plants.forEach((pl, i) => {
      const e = grow((.05 + p) * 1.95 - i / N * .95), sw = .025 * Math.sin(t * .8 + i); O.set(pl.lean[0] + sw, 0, pl.lean[1] + sw * .7); Q.setFromEuler(O);
      V.set(pl.x, pl.y, pl.z); S.set(1, Math.max(.001, pl.h * e), 1); M.compose(V, Q, S); stems.setMatrixAt(i, M);
      top.set(0, pl.h * e, 0).applyQuaternion(Q).add(V); S.setScalar(Math.max(.001, pl.s * Math.max(0, e * 1.5 - .5))); O.set(O.x + .30, pl.rot, O.z); Qr.setFromEuler(O); M.compose(top, Qr, S);
      for (let j = 0; j < pl.k.n; j++) petals.setMatrixAt(pl.first + j, M);
      M2.makeTranslation(0, .012, 0).premultiply(M); hearts.setMatrixAt(i, M2);
      S.setScalar(Math.max(.001, e)); V.y += pl.h * e * .25; M.compose(V, Q, S); petals.setMatrixAt(pl.first + pl.k.n, M); V.y += pl.h * e * .18; M.compose(V, Q, S); petals.setMatrixAt(pl.first + pl.k.n + 1, M);
    });
    stems.instanceMatrix.needsUpdate = hearts.instanceMatrix.needsUpdate = petals.instanceMatrix.needsUpdate = true;
  }
  return { group: g, update };
}
