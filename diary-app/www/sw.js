const cacheName = 'evolyra-diary-110';
const files = ['index.html','privacy.html','cloud-config.js?v=110','cloud-core.js?v=110','cloud-provider.js?v=110','cloud.js?v=110','app.js?v=110','diary.js?v=110','ink.js?v=110','art.js?v=110','storage.js?v=110','welcome.js?v=110','welcome.css?v=110','style.css?v=110','diary.css?v=110','logo.png','icon-192.png','icon-512.png','OpenSans-Regular.ttf','OpenSans-Semibold.ttf','OpenSans-Bold.ttf','manifest.webmanifest'];
self.addEventListener('install', e => e.waitUntil(caches.open(cacheName).then(c => c.addAll(files)).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(names=>Promise.all(names.filter(n=>n.startsWith('evolyra-diary-')&&n!==cacheName).map(n=>caches.delete(n)))).then(()=>self.clients.claim())));
self.addEventListener('fetch', e => {
  if(e.request.method !== 'GET' || new URL(e.request.url).origin!==self.location.origin) return;
  if(new URL(e.request.url).pathname.endsWith('/oauth-callback.html'))return;
  if(e.request.mode==='navigate') { e.respondWith(fetch(e.request).catch(()=>caches.match(e.request).then(v=>v||caches.match('index.html'))));return; }
  if(files.some(f=>new URL(f,self.location.href).href===e.request.url)) e.respondWith(caches.match(e.request).then(v=>v||fetch(e.request)));
});
