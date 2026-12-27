const cacheName = 'evolyra-diary-040-rc1';
const files = ['index.html','app.js?v=040','diary.js?v=040','ink.js?v=040','art.js?v=040','storage.js?v=040','welcome.js?v=040','welcome.css?v=040','style.css?v=040','diary.css?v=040','logo.png','icon-192.png','icon-512.png','OpenSans-Regular.ttf','OpenSans-Semibold.ttf','OpenSans-Bold.ttf','manifest.webmanifest'];
self.addEventListener('install', e => e.waitUntil(caches.open(cacheName).then(c => c.addAll(files)).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(names=>Promise.all(names.filter(n=>n.startsWith('evolyra-diary-')&&n!==cacheName).map(n=>caches.delete(n)))).then(()=>self.clients.claim())));
self.addEventListener('fetch', e => {
  if(e.request.method !== 'GET' || new URL(e.request.url).origin!==self.location.origin) return;
  if(e.request.mode==='navigate') { e.respondWith(fetch(e.request).catch(()=>caches.match('index.html')));return; }
  if(files.some(f=>new URL(f,self.location.href).href===e.request.url)) e.respondWith(caches.match(e.request).then(v=>v||fetch(e.request)));
});
