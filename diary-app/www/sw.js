const cacheName = 'evolyra-diary-030-rc1';
const files = ['index.html','app.js','diary.js','ink.js','art.js','storage.js','style.css','diary.css','logo.png','icon-192.png','icon-512.png','OpenSans-Regular.ttf','OpenSans-Semibold.ttf','OpenSans-Bold.ttf','manifest.webmanifest'];
self.addEventListener('install', e => e.waitUntil(caches.open(cacheName).then(c => c.addAll(files)).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(names=>Promise.all(names.filter(n=>n.startsWith('evolyra-diary-')&&n!==cacheName).map(n=>caches.delete(n)))).then(()=>self.clients.claim())));
self.addEventListener('fetch', e => {
  if(e.request.method !== 'GET' || new URL(e.request.url).origin!==self.location.origin) return;
  if(e.request.mode==='navigate') { e.respondWith(fetch(e.request).catch(()=>caches.match('index.html')));return; }
  if(files.some(f=>new URL(f,self.location.href).href===e.request.url)) e.respondWith(caches.match(e.request).then(v=>v||fetch(e.request)));
});
