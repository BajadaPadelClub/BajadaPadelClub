/* X3 Padel Club service worker (v10)
   - pages (index.html, config.js) are network-first so updates reach every phone at once
   - icons and manifest are cache-first
   - only same-origin GET requests with a successful (200) response are cached; Supabase/API calls are never cached */
const C = 'x3club-v10';
const CORE = ['./', './index.html', './manifest.webmanifest', './icons/icon-192.png', './icons/icon-512.png'];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(C).then(c => c.addAll(CORE).catch(() => {})).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x !== C).map(x => caches.delete(x)))).then(() => self.clients.claim()));
});
function save(req, res) {
  if (res && res.ok && res.status === 200 && res.type === 'basic') { const copy = res.clone(); caches.open(C).then(c => c.put(req, copy)); }
  return res;
}
self.addEventListener('fetch', e => {
  const req = e.request, u = new URL(req.url);
  if (req.method !== 'GET' || u.origin !== location.origin) return;
  const fresh = req.mode === 'navigate' || u.pathname.endsWith('.html') || u.pathname.endsWith('/config.js') || u.pathname.endsWith('/sw.js') || u.pathname.endsWith('.xml') || u.pathname.endsWith('.txt');
  if (fresh) {
    e.respondWith(fetch(req, { cache: 'no-store' }).then(r => save(req, r))
      .catch(() => caches.match(req).then(r => r || (req.mode === 'navigate' ? caches.match('./index.html') : Response.error()))));
    return;
  }
  e.respondWith(caches.match(req).then(r => r || fetch(req).then(res => save(req, res))));
});
