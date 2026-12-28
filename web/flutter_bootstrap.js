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
  var partner = '%PARTNER_ORIGIN%'; // tool/web/build.py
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

  {{flutter_js}}
  {{flutter_build_config}}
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
