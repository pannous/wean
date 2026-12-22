// Cross-origin isolation for a host that cannot send headers (GitHub Pages): this service worker adds them to every
// response of the page, so SharedArrayBuffer exists and tasks run on Workers (host.js prepareTaskPool). index.html
// registers it and reloads once; the test server sends the headers itself (test_in_browser.py).
// A file of one build (host.js ofThisBuild: ?build=…) never changes: it is downloaded once and served from that build's
// cache after, so a reload starts the compiler's worker without asking the network again; older builds' caches go.
const BUILD_PARAMETER = "build";
const BUILD_CACHE_PREFIX = "build ";
const ISOLATION_HEADERS = { "Cross-Origin-Embedder-Policy": "require-corp", "Cross-Origin-Opener-Policy": "same-origin" };

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()));
self.addEventListener("fetch", event => {
	const request = event.request;
	if (request.cache === "only-if-cached" && request.mode !== "same-origin") return;
	// isolation headers matter only on this site's own responses; a cross-origin request (the bug button's POST to
	// pannous.com) goes to the network untouched: refetched here it failed in Safari with "Load failed"
	const url = new URL(request.url);
	if (url.origin !== self.location.origin) return;
	const build = request.method === "GET" && url.searchParams.get(BUILD_PARAMETER);
	event.respondWith((build ? ofBuild(request, build) : fetch(request)).then(isolated));
});

async function ofBuild(request, build) {
	const name = BUILD_CACHE_PREFIX + build;
	const cache = await caches.open(name);
	const cached = await cache.match(request);
	if (cached) return cached;
	const response = await fetch(request);
	if (!response.ok) return response;
	await cache.put(request, response.clone());
	const older = (await caches.keys()).filter(other => other.startsWith(BUILD_CACHE_PREFIX) && other !== name);
	await Promise.all(older.map(other => caches.delete(other)));
	return response;
}

function isolated(response) {
	if (response.status === 0) return response; // opaque: nothing to add
	const headers = new Headers(response.headers);
	for (const [name, value] of Object.entries(ISOLATION_HEADERS)) headers.set(name, value);
	return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
}
