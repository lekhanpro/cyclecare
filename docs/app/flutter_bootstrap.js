// Runs before Flutter: closes the door to other websites, makes the page
// behave like an app, then starts it. Kept small and without any records.
(function () {
  'use strict';
  var root = document.documentElement;
  var get = function (name) { try { return localStorage.getItem(name); } catch (_) { return null; } };

  // ── Whom this page may talk to ───────────────────────────────────────────
  // This website, and the hosts the person allowed: their own assistant. A
  // second policy can only take away from the one in index.html.
  var hosts = (get('cc-web-hosts') || '').split(' ').filter(function (h) {
    return /^[a-z0-9.-]+(:\d+)?$/i.test(h);
  }).map(function (h) { return 'https://' + h; });
  var partner = ''; // tool/web/build.py
  if (/^https:\/\/[a-z0-9.-]+$/i.test(partner)) hosts.push(partner);
  var policy = document.createElement('meta');
  policy.httpEquiv = 'Content-Security-Policy';
  policy.content = "connect-src 'self' data: blob: " + hosts.join(' ');
  document.head.appendChild(policy);

  // Nobody else's page may show the app inside itself. A meta policy cannot
  // say that.
  if (window.top !== window.self) {
    say('Open CycleCare on its own to use it.');
    return;
  }

  // ── Look ─────────────────────────────────────────────────────────────────
  var look = get('cc-web-look');
  if (look === 'light' || look === 'dark') root.dataset.look = look;
  var dark = look === 'dark' || (look !== 'light' && matchMedia('(prefers-color-scheme: dark)').matches);
  document.getElementById('bar').content = dark ? '#1C1118' : '#FBEFF4';

  // ── The page is an app, not a document ───────────────────────────────────
  // Flutter writes its own viewport line, without the one word that lets the
  // app draw up to the edges of the screen.
  function cover() {
    var meta = document.querySelector('meta[name=viewport]');
    if (meta && meta.content.indexOf('viewport-fit') < 0) meta.content += ', viewport-fit=cover';
  }
  new MutationObserver(cover).observe(document.head, { childList: true });
  ['gesturestart', 'gesturechange', 'dblclick'].forEach(function (name) {
    document.addEventListener(name, function (e) { e.preventDefault(); }, { passive: false });
  });
  document.addEventListener('contextmenu', function (e) {
    if (!/^(input|textarea)$/i.test(e.target.tagName)) e.preventDefault();
  });
  // The keyboard pushes the page up to show a field. The app has already moved
  // the field itself, so the page goes back.
  var settle = function () { if (window.scrollY || window.scrollX) window.scrollTo(0, 0); };
  window.addEventListener('scroll', settle, { passive: true });
  if (window.visualViewport) {
    visualViewport.addEventListener('resize', settle);
    visualViewport.addEventListener('scroll', settle);
  }

  // The text size chosen in the settings of an iPhone. Flutter reads the size
  // of the root element, where 16 pixels are 100 percent; Apple's body text is
  // 17 pixels at the standard size.
  if (window.CSS && CSS.supports('font', '-apple-system-body') && navigator.maxTouchPoints > 0) {
    var ruler = document.createElement('div');
    ruler.style.cssText = 'position:absolute;visibility:hidden;height:0;font:-apple-system-body';
    document.body.appendChild(ruler);
    var measure = function () {
      var size = parseFloat(getComputedStyle(ruler).fontSize);
      if (size > 0) root.style.fontSize = (16 * size / 17).toFixed(2) + 'px';
    };
    measure();
    document.addEventListener('visibilitychange', function () { if (!document.hidden) measure(); });
  }

  // Safari takes the drawing surface away when the phone is short of memory.
  // Flutter makes a new one (see tool/web/build.py), but draws on it only when
  // something moves. The app listens to this and draws at once.
  // In Safari it is a canvas of the page, elsewhere one behind it.
  [window.HTMLCanvasElement, window.OffscreenCanvas].forEach(function (Kind) {
    if (!Kind) return;
    var context = Kind.prototype.getContext;
    Kind.prototype.getContext = function (name) {
      if (/^webgl/.test(name) && !this.watched) {
        this.watched = true;
        this.addEventListener('webglcontextlost', function () {
          window.dispatchEvent(new Event('cc-surface-lost'));
        });
      }
      return context.apply(this, arguments);
    };
  });

  // The licence texts are packed. Everything else is loaded as it is.
  var plain = window.fetch.bind(window);
  window.fetch = function (what, how) {
    var url = typeof what === 'string' ? what : what && what.url || String(what);
    if (!/assets\/NOTICES$/.test(url) || !window.DecompressionStream) return plain(what, how);
    return plain(url + '.gz').then(function (r) {
      if (!r.ok) return r;
      return new Response(r.body.pipeThrough(new DecompressionStream('gzip')), { status: 200 });
    });
  };

  // ── Start ────────────────────────────────────────────────────────────────
  function say(words, again) {
    var p = document.getElementById('start-words'), b = document.getElementById('start-again');
    p.textContent = words;
    p.hidden = false;
    b.hidden = !again;
    b.onclick = function () { location.reload(); };
  }
  var started = false, waiting = setTimeout(function () {
    if (!started) say('This is taking longer than usual. The first start loads the whole app.', true);
  }, 25000);
  window.addEventListener('flutter-first-frame', function () {
    started = true;
    clearTimeout(waiting);
    var start = document.getElementById('start');
    if (start) start.remove();
  }, { once: true });
  var failed = function () {
    if (started) return;
    clearTimeout(waiting);
    say(navigator.onLine === false
      ? 'You are offline, and CycleCare is not on this device yet. Connect once to load it.'
      : 'CycleCare could not start here. It needs iOS 16.4 or newer, or a current browser. Your records are not touched.', true);
  };

  window.addEventListener('error', function (e) {
    if (e.target && e.target.tagName === 'SCRIPT') failed();
  }, true);

  (()=>{var _={blink:!0,gecko:!1,webkit:!1,unknown:!1},K=()=>navigator.vendor==="Google Inc."||navigator.userAgent.includes("Edg/")?"blink":navigator.vendor==="Apple Computer, Inc."?"webkit":navigator.vendor===""&&navigator.userAgent.includes("Firefox")?"gecko":"unknown",C=K(),R=()=>typeof ImageDecoder>"u"?!1:C==="blink",B=()=>typeof Intl.v8BreakIterator<"u"&&typeof Intl.Segmenter<"u",z=()=>{let i=[0,97,115,109,1,0,0,0,1,5,1,95,1,120,0];return WebAssembly.validate(new Uint8Array(i))},M=()=>{let i=document.createElement("canvas");return i.width=1,i.height=1,i.getContext("webgl2")!=null?2:i.getContext("webgl")!=null?1:-1},D=()=>window.chrome&&chrome.runtime&&chrome.runtime.id,w={browserEngine:C,hasImageCodecs:R(),hasChromiumBreakIterators:B(),supportsWasmGC:z(),crossOriginIsolated:window.crossOriginIsolated,webGLVersion:M(),isChromeExtension:D()};function c(...i){return new URL(I(...i),document.baseURI).toString()}function I(...i){return i.filter(e=>!!e).map((e,n)=>n===0?S(e):F(S(e))).filter(e=>e.length).join("/")}function F(i){let e=0;for(;e<i.length&&i.charAt(e)==="/";)e++;return i.substring(e)}function S(i){let e=i.length;for(;e>0&&i.charAt(e-1)==="/";)e--;return i.substring(0,e)}function E(i,e){return i.canvasKitBaseUrl?i.canvasKitBaseUrl:e.engineRevision&&!e.useLocalCanvasKit?I("https://www.gstatic.com/flutter-canvaskit",e.engineRevision):"canvaskit"}var v=class{constructor(){this._scriptLoaded=!1}setTrustedTypesPolicy(e){this._ttPolicy=e}async loadEntrypoint(e){let{entrypointUrl:n=c("main.dart.js"),onEntrypointLoaded:t,nonce:r}=e||{};return this._loadJSEntrypoint(n,t,r)}async load(e,n,t,r,a){a??=l=>{l.initializeEngine(t).then(u=>u.runApp())};let{entrypointBaseUrl:s}=t,{entryPointBaseUrl:o}=t;if(!s&&o&&(console.warn("[deprecated] `entryPointBaseUrl` is deprecated and will be removed in a future release. Use `entrypointBaseUrl` instead."),s=o),e.compileTarget==="dart2wasm")return this._loadWasmEntrypoint(e,n,s,a);{let l=e.mainJsPath??"main.dart.js",u=c(s,l);return this._loadJSEntrypoint(u,a,r)}}didCreateEngineInitializer(e){typeof this._didCreateEngineInitializerResolve=="function"&&(this._didCreateEngineInitializerResolve(e),this._didCreateEngineInitializerResolve=null,delete _flutter.loader.didCreateEngineInitializer),typeof this._onEntrypointLoaded=="function"&&this._onEntrypointLoaded(e)}_loadJSEntrypoint(e,n,t){let r=typeof n=="function";if(!this._scriptLoaded){this._scriptLoaded=!0;let a=this._createScriptTag(e,t);if(r)console.debug("Injecting <script> tag. Using callback."),this._onEntrypointLoaded=n,document.head.append(a);else return new Promise((s,o)=>{console.debug("Injecting <script> tag. Using Promises. Use the callback approach instead!"),this._didCreateEngineInitializerResolve=s,a.addEventListener("error",o),document.head.append(a)})}}async _loadWasmEntrypoint(e,n,t,r){if(!this._scriptLoaded){this._scriptLoaded=!0,this._onEntrypointLoaded=r;let{mainWasmPath:a,jsSupportRuntimePath:s}=e,o=c(t,a),l=c(t,s);this._ttPolicy!=null&&(l=this._ttPolicy.createScriptURL(l));let d=(await import(l)).compileStreaming(fetch(o)),p;e.renderer==="skwasm"?p=(async()=>{let h=await n.skwasm;return window._flutter_skwasmInstance=h,{skwasm:h.wasmExports,skwasmWrapper:h,ffi:{memory:h.wasmMemory}}})():p=Promise.resolve({}),await(await(await d).instantiate(await p,{loadDynamicModule:async(h,j)=>{let A=fetch(c(t,h)),L=c(t,j);this._ttPolicy!=null&&(L=this._ttPolicy.createScriptURL(L));let x=import(L);return[await A,await x]}})).invokeMain()}}_createScriptTag(e,n){let t=document.createElement("script");t.type="application/javascript",n&&(t.nonce=n);let r=e;return this._ttPolicy!=null&&(r=this._ttPolicy.createScriptURL(e)),t.src=r,t}};async function T(i,e,n){if(e<0)return i;let t,r=new Promise((a,s)=>{t=setTimeout(()=>{s(new Error(`${n} took more than ${e}ms to resolve. Moving on.`,{cause:T}))},e)});return Promise.race([i,r]).finally(()=>{clearTimeout(t)})}var g=class{setTrustedTypesPolicy(e){this._ttPolicy=e}loadServiceWorker(e){if(!e||!("serviceWorker"in navigator))return Promise.resolve();let n=()=>{console.warn(`Loading the service worker using Flutter bootstrap is deprecated and will stop working in a future release.
For more details, see: https://github.com/flutter/flutter/issues/156910`)},t=()=>{let{serviceWorkerVersion:r,serviceWorkerUrl:a=c(`flutter_service_worker.js?v=${r}`),timeoutMillis:s=4e3}=e,o=a;this._ttPolicy!=null&&(o=this._ttPolicy.createScriptURL(o));let l=navigator.serviceWorker.register(o).then(u=>this._getNewServiceWorker(u,r)).then(this._waitForServiceWorkerActivation);return T(l,s,"prepareServiceWorker")};return e.serviceWorkerUrl!=null?(n(),t()):navigator.serviceWorker.getRegistration().then(r=>r?t():Promise.resolve())}async _getNewServiceWorker(e,n){if(!e.active&&(e.installing||e.waiting))return console.debug("Installing/Activating first service worker."),e.installing||e.waiting;if(e.active.scriptURL.endsWith(n))return console.debug("Loading from existing service worker."),e.active;{let t=await e.update();return console.debug("Updating service worker."),t.installing||t.waiting||t.active}}async _waitForServiceWorkerActivation(e){if(!e||e.state==="activated")if(e){console.debug("Service worker already active.");return}else throw new Error("Cannot activate a null service worker!");return new Promise((n,t)=>{e.addEventListener("statechange",()=>{e.state==="activated"&&(console.debug("Activated new service worker."),n())})})}};var y=class{constructor(e,n="flutter-js"){let t=e||[/\.js$/,/\.mjs$/];window.trustedTypes&&(this.policy=trustedTypes.createPolicy(n,{createScriptURL:function(r){if(r.startsWith("blob:"))return r;let a=new URL(r,window.location),s=a.pathname.split("/").pop();if(t.some(l=>l.test(s)))return a.toString();console.error("URL rejected by TrustedTypes policy",n,":",r,"(download prevented)")}}))}};var k=i=>{let e=WebAssembly.compileStreaming(fetch(i));return(n,t)=>((async()=>{let r=await e,a=await WebAssembly.instantiate(r,n);t(a,r)})(),{})};var U=(i,e,n,t)=>(window.flutterCanvasKitLoaded=(async()=>{if(window.flutterCanvasKit)return window.flutterCanvasKit;let r=n.hasChromiumBreakIterators&&n.hasImageCodecs;if(!r&&e.canvasKitVariant=="chromium")throw"Chromium CanvasKit variant specifically requested, but unsupported in this browser";let a=r&&e.canvasKitVariant!=="full",s=t;e.canvasKitVariant=="experimentalWebParagraph"?s=c(s,"experimental_webparagraph"):a&&(s=c(s,"chromium"));let o=c(s,"canvaskit.js");i.flutterTT.policy&&(o=i.flutterTT.policy.createScriptURL(o));let l=k(c(s,"canvaskit.wasm")),u=await import(o);return window.flutterCanvasKit=await u.default({instantiateWasm:l}),window.flutterCanvasKit})(),window.flutterCanvasKitLoaded);var W=async(i,e,n,t)=>{let a=!n.hasImageCodecs||!n.hasChromiumBreakIterators?"skwasm_heavy":e.enableWimp?"wimp":"skwasm",s=c(t,`${a}.js`),o=s;i.flutterTT.policy&&(o=i.flutterTT.policy.createScriptURL(o));let l=k(c(t,`${a}.wasm`));return await(await import(o)).default({skwasmSingleThreaded:e.enableWimp||!n.crossOriginIsolated||n.isChromeExtension||e.forceSingleThreadedSkwasm,instantiateWasm:l,locateFile:(d,p)=>d.endsWith(".ww.js")?URL.createObjectURL(new Blob([`
"use strict";

let eventListener;
eventListener = (message) => {
    const pendingMessages = [];
    const data = message.data;
    data["instantiateWasm"] = (info,receiveInstance) => {
        const instance = new WebAssembly.Instance(data["wasm"], info);
        return receiveInstance(instance, data["wasm"])
    };
    import(data.js).then(async (skwasm) => {
        await skwasm.default(data);

        removeEventListener("message", eventListener);
        for (const message of pendingMessages) {
            dispatchEvent(message);
        }
    });
    removeEventListener("message", eventListener);
    eventListener = (message) => {

        pendingMessages.push(message);
    };

    addEventListener("message", eventListener);
};
addEventListener("message", eventListener);
`],{type:"application/javascript"})):c(t,d),mainScriptUrlOrBlob:s})};var P=w.supportsWasmGC,G=P&&w.webGLVersion>0,b=class{async loadEntrypoint(e){let{serviceWorker:n,...t}=e||{},r=new y,a=new g;a.setTrustedTypesPolicy(r.policy),await a.loadServiceWorker(n).catch(o=>{console.warn("Exception while loading service worker:",o)});let s=new v;return s.setTrustedTypesPolicy(r.policy),this.didCreateEngineInitializer=s.didCreateEngineInitializer.bind(s),s.loadEntrypoint(t)}async load({serviceWorkerSettings:e,onEntrypointLoaded:n,nonce:t,config:r}={}){r??={};let a=_flutter.buildConfig;if(!a)throw"FlutterLoader.load requires _flutter.buildConfig to be set";let s=r.wasmAllowList?.[w.browserEngine]??_[w.browserEngine],o=m=>{switch(m){case"skwasm":return G&&s;default:return!0}},l=m=>m.compileTarget==="dart2wasm"&&!P||r.renderer&&r.renderer!=m.renderer?!1:o(m.renderer),u=a.builds.find(l);if(!u)throw"FlutterLoader could not find a build compatible with configuration and environment.";let d={};d.flutterTT=new y,e&&(d.serviceWorkerLoader=new g,d.serviceWorkerLoader.setTrustedTypesPolicy(d.flutterTT.policy),await d.serviceWorkerLoader.loadServiceWorker(e).catch(m=>{console.warn("Exception while loading service worker:",m)}));let p=E(r,a);u.renderer==="canvaskit"?d.canvasKit=U(d,r,w,p):u.renderer==="skwasm"&&(d.skwasm=W(d,r,w,p));let f=new v;return f.setTrustedTypesPolicy(d.flutterTT.policy),this.didCreateEngineInitializer=f.didCreateEngineInitializer.bind(f),f.load(u,d,r,t,n)}};window._flutter||(window._flutter={});window._flutter.loader||(window._flutter.loader=new b);})();
//# sourceMappingURL=flutter.js.map

  if (!window._flutter) {
  window._flutter = {};
}
_flutter.buildConfig = {"engineRevision":"425cfb54d01a9472b3e81d9e76fd63a4a44cfbcb","builds":[{"compileTarget":"dart2js","renderer":"canvaskit","mainJsPath":"main.dart.js"}],"useLocalCanvasKit":true};

  try {
    _flutter.loader.load({
      config: {
        nonce: 'cyclecare',
        fontFallbackBaseUrl: 'fonts/',
        canvasKitBaseUrl: 'canvaskit/'
      },
      onEntrypointLoaded: function (engine) {
        engine.initializeEngine({ nonce: 'cyclecare', fontFallbackBaseUrl: 'fonts/', canvasKitBaseUrl: 'canvaskit/' })
          .then(function (app) { return app.runApp(); })
          .catch(function (e) { console.error(e); failed(); });
      }
    }).catch(function (e) { console.error(e); failed(); });
  } catch (e) { console.error(e); failed(); }
})();
