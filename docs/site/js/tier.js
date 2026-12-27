// Runs before the first paint: which light, and how much motion. Only two things are ever stored.
(() => {
  const r = document.documentElement, get = (k) => { try { return localStorage.getItem(k); } catch { return null; } };
  const mq = (q) => matchMedia(q).matches;
  r.dataset.js = "";
  r.dataset.theme = get("theme") || (mq("(prefers-color-scheme: dark)") ? "dark" : "light");
  const own = get("motion"), n = navigator, save = n.connection && n.connection.saveData;
  r.dataset.tier = own === "still" || (!own && mq("(prefers-reduced-motion: reduce)")) ? "still"
    : save || (n.deviceMemory && n.deviceMemory < 3) || !("WebGL2RenderingContext" in window) ? "lite" : "full";
  if (r.dataset.tier !== "still") r.dataset.move = "";
  // A very small or very enlarged page keeps the calm layout.
  // The film needs WebGL 2. Its layout is chosen here, before anything is painted, so nothing jumps later.
  if (r.dataset.tier === "full" && innerWidth >= 340 && innerHeight >= 520) r.dataset.film = "";
})();
