// Der Zwischenspeicher aus Build #368 ließ das Spiel am Handy nach dem Ladebalken hängen. Diese Datei ersetzt ihn:
// Sie löscht den Speicher und meldet sich selbst ab, danach lädt die Seite wieder ganz normal.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil((async () => {
	for (const k of await caches.keys()) await caches.delete(k);
	await self.registration.unregister();
	for (const c of await self.clients.matchAll({ type: 'window' })) c.navigate(c.url);
})()));
