// Свежая версия берётся из сети, без сети открывается сохранённая.
// Запросы к API (с пропуском в заголовке) не сохраняются: у приложения свой кэш.
const CACHE = 'fittrack';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', (e) => {
  const r = e.request;
  const own = new URL(r.url).origin === self.location.origin;
  if (r.method !== 'GET' || !own || r.headers.has('Authorization')) return;
  e.respondWith(
    fetch(r)
      .then((res) => {
        if (res.ok) {
          const copy = res.clone();
          e.waitUntil(caches.open(CACHE).then((c) => c.put(r, copy)));
        }
        return res;
      })
      .catch(async () => (await caches.match(r)) || Response.error()),
  );
});
