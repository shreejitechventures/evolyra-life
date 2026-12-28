const cacheName = 'evolyra-diary-120-seo1';
const files = ['index.html','privacy.html','about.html','cloud-config.js?v=120','cloud-core.js?v=120','cloud-provider.js?v=120','cloud-google.js?v=120','cloud.js?v=120','app.js?v=120','diary.js?v=120','ink.js?v=120','art.js?v=120','storage.js?v=120','welcome.js?v=120','welcome.css?v=120','style.css?v=120','diary.css?v=120','logo.png','icon-192.png','icon-512.png','OpenSans-Regular.ttf','OpenSans-Semibold.ttf','OpenSans-Bold.ttf','manifest.webmanifest'];
self.addEventListener('install', e => e.waitUntil(caches.open(cacheName).then(c => c.addAll(files)).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(names=>Promise.all(names.filter(n=>n.startsWith('evolyra-diary-')&&n!==cacheName).map(n=>caches.delete(n)))).then(()=>self.clients.claim())));
self.addEventListener('fetch', e => {
  if(e.request.method !== 'GET' || new URL(e.request.url).origin!==self.location.origin) return;
  if(['/oauth-callback.html','/google-auth.html','/google-auth.js'].some(s=>new URL(e.request.url).pathname.endsWith(s)))return;
  if(e.request.mode==='navigate') { e.respondWith(fetch(e.request).catch(()=>caches.match(e.request).then(v=>v||caches.match('index.html'))));return; }
  if(files.some(f=>new URL(f,self.location.href).href===e.request.url)) e.respondWith(caches.match(e.request).then(v=>v||fetch(e.request)));
});
