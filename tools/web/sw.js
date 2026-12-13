// Zwischenspeicher fürs Handy (53. Chat): Nach dem ersten Laden liegen Engine und Spieldaten im Browser-Speicher.
// Wirft der Browser den Tab beim Minimieren weg, startet das Spiel danach ohne neuen Download.
// index.html kommt immer frisch aus dem Netz (sonst sähe Max nach einem Push den alten Build).
// Die Spieldaten heißen pro Build anders (index-<Nr>.pck); alte Builds werden beim Wechsel gelöscht.
const CACHE = 'aschen-' + new URL(self.location).searchParams.get('b');

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil((async () => {
	for (const k of await caches.keys()) if (k !== CACHE) await caches.delete(k);
	await self.clients.claim();
})()));

self.addEventListener('fetch', (e) => {
	const r = e.request;
	if (r.method !== 'GET' || !r.url.startsWith(self.registration.scope)) return;
	if (r.mode === 'navigate' || r.url.endsWith('.html')) {
		e.respondWith(fetch(r).then(async (res) => {
			if (res.ok) await (await caches.open(CACHE)).put(r, res.clone());
			return res;
		}).catch(() => caches.match(r)));   // ohne Netz: letzter Stand
		return;
	}
	e.respondWith((async () => {
		const c = await caches.open(CACHE);
		const hit = await c.match(r);
		if (hit) return hit;
		const res = await fetch(r);
		if (res.ok) await c.put(r, res.clone());
		return res;
	})());
});
