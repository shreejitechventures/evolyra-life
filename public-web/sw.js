const cacheName = 'evolyra-diary-100-seo2';
const files = ['index.html','privacy.html','about.html','app.js?v=100','diary.js?v=100','ink.js?v=100','art.js?v=100','storage.js?v=100','welcome.js?v=100','welcome.css?v=100','style.css?v=100','diary.css?v=100','logo.png','icon-192.png','icon-512.png','OpenSans-Regular.ttf','OpenSans-Semibold.ttf','OpenSans-Bold.ttf','manifest.webmanifest'];
self.addEventListener('install', e => e.waitUntil(caches.open(cacheName).then(c => c.addAll(files)).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(names=>Promise.all(names.filter(n=>n.startsWith('evolyra-diary-')&&n!==cacheName).map(n=>caches.delete(n)))).then(()=>self.clients.claim())));
self.addEventListener('fetch', e => {
  if(e.request.method !== 'GET' || new URL(e.request.url).origin!==self.location.origin) return;
  if(e.request.mode==='navigate') { e.respondWith(fetch(e.request).catch(()=>caches.match(e.request).then(v=>v||caches.match('index.html'))));return; }
  if(files.some(f=>new URL(f,self.location.href).href===e.request.url)) e.respondWith(caches.match(e.request).then(v=>v||fetch(e.request)));
});
