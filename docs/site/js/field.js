// The wall of pictures under the lens, and the words that become pictures. Both rest unless the page or a hand moves them.
(() => {
  const root = document.documentElement, $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), part = (t, a, b) => clamp((t - a) / (b - a)), lerp = (a, b, t) => a + (b - a) * t;
  const io = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
  const near = (v, to, dt, tau) => { const n = to + (v - to) * Math.exp(-dt / tau); return Math.abs(n - to) < 4e-4 * Math.max(1, Math.abs(to)) ? to : n; };
  if (root.dataset.tier === "still") return;

  // ── The lens. One rectangle, one picture, real refraction ──
  const el = $("#field");
  if (el) new IntersectionObserver((es, o) => { if (es[0].isIntersecting) { o.disconnect(); lens(el); } }, { rootMargin: "120% 0px" }).observe(el);
  function lens(el) {
    const c = document.createElement("canvas"), gl = c.getContext("webgl2", { alpha: true, antialias: false, premultipliedAlpha: true }); if (!gl) return el.classList.add("flat");
    const cols = +el.dataset.cols, rows = +el.dataset.rows, names = JSON.parse(el.dataset.names), tag = $("#lens-name");
    const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); return o; }, pr = gl.createProgram();
    gl.attachShader(pr, sh(gl.VERTEX_SHADER, "#version 300 es\nin vec2 p; void main(){ gl_Position=vec4(p,0.,1.); }"));
    // Rows slide against each other. The lens is a slice of a glass ball: it enlarges in the middle and bends at its rim.
    gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, `#version 300 es
      precision highp float; uniform sampler2D s; uniform vec2 v,g,l; uniform float cell,shift,R,dark; out vec4 o;
      vec4 at(vec2 p,float bias){ float r=floor(p.y/cell); float dir=mod(r,2.)*2.-1.; float x=p.x+shift*dir*(.6+.22*mod(r*2.,3.))+r*cell*.37; vec2 q=vec2(x,p.y)/cell; q.y=mod(q.y+g.y*4.,g.y); q.x=mod(q.x+r*5.,g.x);
        vec2 dx=vec2(1./cell,0.)*exp2(bias); return textureGrad(s,q/g,dx/g.x,vec2(0.,dx.x/g.y)); }
      void main(){ vec2 p=vec2(gl_FragCoord.x,v.y-gl_FragCoord.y); vec2 d=p-l; float r=length(d)/R; vec4 c=at(p,0.); float px=1.5/R;
        float sh=exp(-pow(max(length(d-vec2(0.,R*.16))/R-.86,0.)*4.2,2.)); vec4 back=vec4(c.rgb,c.a);
        back=mix(back,vec4(vec3(.20,.05,.14)*.0,1.)*vec4(1.,1.,1.,.0)+vec4(vec3(.24,.09,.17),1.)*.30,sh*.55*(1.-dark*.2));
        if(r<1.+px){ float z=sqrt(max(0.,1.-r*r)); float k=mix(1.55,.50,pow(z,.62)); vec2 q=l+d*k; float e=pow(r,7.)*.05;
          vec4 a=at(l+d*(k-e),-.8), b=at(q,-.8), f=at(l+d*(k+e),-.8); vec4 G=vec4(a.r,b.g,f.b,(a.a+b.a+f.a)/3.);
          vec3 body=mix(vec3(1.,.975,.985),vec3(.27,.17,.23),dark); float veil=mix(.60,.72,dark); G=G+vec4(body*veil,veil)*(1.-G.a);
          vec3 n=vec3(d/R,z); float rim=smoothstep(.86,1.,r); vec3 ir=.5+.5*cos(6.283*(vec3(0.,.33,.67)+r*1.1+n.x*.3)); G.rgb+=ir*rim*.10; G.rgb*=1.-.26*smoothstep(.80,.97,r)*(1.-smoothstep(.97,1.,r));
          float hi=smoothstep(.16,.02,abs(length(n.xy-vec2(-.18,-.22))-.62))*smoothstep(-.2,.75,dot(normalize(n.xy+1e-4),normalize(vec2(-.62,-.78)))); G+=vec4(hi*.62); G+=vec4(smoothstep(.955,.985,r)*.42*(.5-.5*dot(n.xy,vec2(.5,.8)))+smoothstep(.95,1.,r)*.12);
          G=min(G,vec4(1.)); c=mix(G,back,smoothstep(1.-px,1.+px,r)); } else c=back;
        float edge=1.; o=c*edge; }`)); gl.linkProgram(pr); if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) return el.classList.add("flat"); gl.useProgram(pr);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW); const pl = gl.getAttribLocation(pr, "p"); gl.enableVertexAttribArray(pl); gl.vertexAttribPointer(pl, 2, gl.FLOAT, false, 0, 0);
    const U = Object.fromEntries(["v", "g", "l", "cell", "shift", "R", "dark"].map((k) => [k, gl.getUniformLocation(pr, k)]));
    const im = new Image(); im.src = el.dataset.sheet;
    im.decode().then(() => {
      gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im); gl.generateMipmap(gl.TEXTURE_2D);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); const an = gl.getExtension("EXT_texture_filter_anisotropic"); if (an) gl.texParameteri(gl.TEXTURE_2D, an.TEXTURE_MAX_ANISOTROPY_EXT, 4);
      el.append(c, tag); start();
    }).catch(() => el.classList.add("flat"));
    let W = 1, HH = 1, D = 1, x = .3, y = .5, hx = null, hy = null, seen = false, awake = false, last = 0, sh0 = null, said = "";
    const size = () => { D = Math.min(devicePixelRatio, 1.5); W = el.clientWidth; HH = el.clientHeight; c.width = W * D; c.height = HH * D; };
    const wake = () => { if (!awake && seen) { awake = true; last = performance.now(); requestAnimationFrame(tick); } };
    function tick(now) {
      awake = false; if (!c.isConnected) return; const dt = clamp(now - last, 1, 50); last = now; const r = el.getBoundingClientRect(), p = clamp((innerHeight - r.top) / (innerHeight + r.height)), cell = HH / (HH > 520 ? 5 : 4.4), R = Math.min(HH * .30, W * .30);
      const to = p * cell * 9, tx = hx ?? lerp(.16, .84, io(part(p, .22, .80))), ty = hy ?? .5 + .16 * Math.sin(p * 9); sh0 ??= to;
      const b = [x, y, sh0].join(); x = near(x, tx, dt, hx === null ? 130 : 60); y = near(y, ty, dt, hy === null ? 130 : 60); sh0 = near(sh0, to, dt, 90);
      gl.viewport(0, 0, c.width, c.height); gl.uniform2f(U.v, c.width, c.height); gl.uniform2f(U.g, cols, rows); gl.uniform2f(U.l, x * c.width, y * c.height); gl.uniform1f(U.cell, cell * D); gl.uniform1f(U.shift, (sh0 + W) * D); gl.uniform1f(U.R, R * D); gl.uniform1f(U.dark, root.dataset.theme === "dark" ? 1 : 0); gl.drawArrays(gl.TRIANGLES, 0, 3);
      // Which picture is in the middle? The same sums as in the shader.
      const row = Math.floor(y * HH / cell), dir = (row % 2) * 2 - 1, X = x * W + (sh0 + W) * dir * (.6 + .22 * ((row * 2) % 3)) + row * cell * .37, m = (a, n) => ((a % n) + n) % n, name = names[m(row, rows) * cols + Math.floor(m(X / cell + row * 5, cols))];
      if (name !== said) { said = name; tag.textContent = name; tag.hidden = false; }
      tag.style.transform = `translate(${clamp(x * W, 80, W - 80).toFixed(1)}px,${Math.min(HH - 46, y * HH + R + 16).toFixed(1)}px)`;
      if (b !== [x, y, sh0].join()) wake();
    }
    function start() {
      el.classList.add("live"); size(); new IntersectionObserver((es) => { seen = es[0].isIntersecting; wake(); }).observe(el); addEventListener("scroll", wake, { passive: true }); new ResizeObserver(() => { size(); wake(); }).observe(el);
      new MutationObserver(wake).observe(root, { attributes: true, attributeFilter: ["data-theme"] });
      const hand = (e) => { const r = el.getBoundingClientRect(); hx = clamp((e.clientX - r.left) / r.width); hy = clamp((e.clientY - r.top) / r.height, .1, .9); wake(); };
      el.addEventListener("pointermove", hand); el.addEventListener("pointerdown", hand); for (const k of ["pointerleave", "pointercancel"]) el.addEventListener(k, () => { hx = hy = null; wake(); });
    }
  }

  // ── Words become pictures: each phrase is underlined, lifts off, travels an arc and lands in the log ──
  const log = $(".log");
  if (log) {
    const stage = $(".stage", log); let G = {}, v = -1, bits = [], awake = false, last = 0, seen = false; const topOf = (e) => e.getBoundingClientRect().top + scrollY;
    const measure = () => {
      const say = $(".say:not([hidden])", log), pinned = getComputedStyle(stage).position === "sticky", VH = innerHeight; v = -1;
      bits = $$("li[data-w]", say).map((li) => ({ li, im: $("img", li), mk: $(`mark[data-w="${li.dataset.w}"]`, say) }));
      for (const b of bits) { b.li.style.cssText = ""; b.im.style.cssText = ""; b.mk.style.cssText = ""; }
      for (const b of bits) { const a = b.mk.getBoundingClientRect(), c = b.im.getBoundingClientRect(); b.dx = a.left + a.width / 2 - c.left - c.width / 2; b.dy = a.top + a.height / 2 - c.top - c.height / 2; }
      const top = topOf(log), at = topOf(say); G = { ...G, from: pinned ? top + VH * .04 : at - VH * .62, to: pinned ? top + log.offsetHeight - VH * 1.12 : at - VH * .06 };
    };
    const wake = () => { if (!awake && seen) { awake = true; last = performance.now(); requestAnimationFrame(tick); } };
    function tick(now) {
      awake = false; const dt = clamp(now - last, 1, 50); last = now; const y = scrollY; let to = part(y, G.from, G.to), auto = false;
      if (G.now) { const t = part(now - G.now, 0, 2400); auto = t < 1; to = t; if (!auto && y >= G.to) G.now = 0; }
      if (v === to && !auto) return; v = v < 0 ? to : near(v, to, dt, 70); const n = bits.length, step = .84 / n;
      bits.forEach((b, i) => {
        const ink = part(v, i * step, i * step + .10), t = io(part(v, i * step + .07, i * step + .35)), k = 1 - t, lift = Math.sin(t * Math.PI);
        b.mk.style.backgroundSize = `${ink * 100}% 3px`; b.mk.style.opacity = lerp(1, .55, t);
        b.im.style.transform = t >= 1 ? "" : `translate(${b.dx * k}px,${b.dy * k - lift * 90}px) scale(${lerp(.55, 1, t) + lift * .5}) rotate(${lift * -9}deg)`; b.im.style.opacity = part(t, 0, .10);
        b.li.style.setProperty("--in", part(t, .82, 1).toFixed(3)); b.li.style.zIndex = t > 0 && t < 1 ? 3 : "";
      });
      if (v !== to || auto) wake();
    }
    new IntersectionObserver((es) => { seen = es[0].isIntersecting; if (seen) { measure(); wake(); } }, { rootMargin: "20% 0px" }).observe(log);
    addEventListener("scroll", wake, { passive: true }); addEventListener("resize", () => { measure(); wake(); }); addEventListener("cc:say", () => { measure(); G.now = performance.now(); wake(); });
  }
})();
