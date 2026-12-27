"""Bundle the release assets for offline use at a root or project subpath."""
import hashlib
import json
from pathlib import Path
import shutil
import sys

root=Path(sys.argv[1] if len(sys.argv)>1 else 'app/build/web')
index=root/'index.html'
html=index.read_text().replace('<base href="/">','<base href="./">')
html=html.replace('A new Flutter project.', 'An offline-first planner for daily tasks, goals and habits.')
index.write_text(html)
manifest=root/'manifest.json'
meta=json.loads(manifest.read_text())
meta.update(start_url='./',scope='./',orientation='any')
manifest.write_text(json.dumps(meta,indent=2))
fonts=root/'assets'/'fonts'
fonts.mkdir(exist_ok=True)
font_manifest=root/'assets'/'FontManifest.json'
families=json.loads(font_manifest.read_text())
for family,filename in [('Roboto','NotoSans'),('NotoSansGujarati','NotoSansGujarati'),('NotoSansDevanagari','NotoSansDevanagari')]:
    entry={'family':family,'fonts':[]}
    for weight,style in [(400,'Regular'),(700,'Bold')]:
        src=Path('/usr/share/fonts/truetype/noto')/f'{filename}-{style}.ttf'
        shutil.copy2(src,fonts/src.name)
        entry['fonts'].append({'asset':'fonts/'+src.name,'weight':weight})
    families=[f for f in families if f['family']!=family]+[entry]
font_manifest.write_text(json.dumps(families))
shutil.copy2('/usr/share/doc/fonts-noto-core/copyright',fonts/'Noto-LICENSE.txt')
# Retain the generated loader and build configuration. Use the bundled
# renderer and register a first-party worker for static assets only.
bootstrap=root/'flutter_bootstrap.js'
code,sep,_=bootstrap.read_text().rpartition('_flutter.loader.load(')
assert sep and 'buildConfig' in code
bootstrap.write_text(code+"""_flutter.loader.load({config: {
  canvasKitBaseUrl: new URL('canvaskit/',document.baseURI).href
}});
if ('serviceWorker' in navigator && window.isSecureContext) {
  navigator.serviceWorker.register('./flutter_service_worker.js',{scope:'./'}).catch(() => {
    console.warn('Offline cache unavailable. Check browser storage.');
  });
}
""")
sw=root/'flutter_service_worker.js'
files=sorted(p.relative_to(root).as_posix() for p in root.rglob('*')
             if p.is_file() and p!=sw and not p.name.endswith(('.map','.symbols'))
             and not p.name.startswith(('skwasm','wimp')) and not p.name.startswith('.'))
assert {'index.html','main.dart.js','flutter_bootstrap.js','canvaskit/canvaskit.wasm'}.issubset(files)
digest=hashlib.sha256()
for name in files:
    digest.update(name.encode())
    digest.update((root/name).read_bytes())
sw.write_text('const FILES='+json.dumps(files)+';\nconst REVISION="'+digest.hexdigest()+'";\n'+"""
const scope = self.registration.scope;
const prefix = 'evolyra-life-static-' + scope + ':';
const cacheName = prefix + REVISION;
const assets = new Set(FILES.map(p => new URL(p,scope).href));
self.addEventListener('install', e => e.waitUntil((async () => {
  const cache = await caches.open(cacheName);
  await cache.addAll([...assets].map(url => new Request(url,{cache:'reload',credentials:'omit'})));
})()));
self.addEventListener('activate', e => e.waitUntil((async () => {
  for (const key of await caches.keys()) {
    if (key.startsWith(prefix) && key!==cacheName) await caches.delete(key);
  }
  await self.clients.claim();
})()));
self.addEventListener('fetch', e => {
  const req=e.request;
  if (req.method!=='GET'||req.headers.has('Authorization')||req.headers.has('Range')) return;
  const url=new URL(req.url);
  if (url.search || url.origin!==self.location.origin) return;
  const key = url.href===scope ? new URL('index.html',scope).href : url.href;
  if (!assets.has(key)) return;
  e.respondWith(caches.open(cacheName).then(async cache => (await cache.match(key)) || fetch(req)));
});
""")
print('Offline assets:',len(files))
