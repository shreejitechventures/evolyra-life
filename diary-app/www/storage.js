// The approved diary UI uses one atomic local snapshot; IndexedDB avoids the
// ~5 MB localStorage quota for compressed photos and multi-sheet handwriting.
const diaryStorage = (() => {
  const dbName = 'evolyra-life-diary-v3', storeName = 'planner';
  let promise, chain = Promise.resolve();
  function db() {
    return promise ??= new Promise((resolve, reject) => {
      const request = indexedDB.open(dbName, 1);
      request.onupgradeneeded = () => request.result.createObjectStore(storeName);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
      request.onblocked = () => reject(Error('Storage is blocked by another tab.'));
    });
  }
  async function read() {
    const d = await db();
    return new Promise((resolve, reject) => {
      const r = d.transaction(storeName).objectStore(storeName).get('snapshot');
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(r.error);
    });
  }
  function write(snapshot) {
    const copy = structuredClone(snapshot);
    const next = chain.catch(() => {}).then(async () => {
      const d = await db();
      return new Promise((resolve, reject) => {
        const t = d.transaction(storeName, 'readwrite');
        t.objectStore(storeName).put(copy, 'snapshot');
        t.oncomplete = resolve;
        t.onerror = () => reject(t.error);
        t.onabort = () => reject(t.error || Error('Save aborted'));
      });
    });
    chain = next;
    return next;
  }
  return { read, write, pending: () => chain };
})();

// Only explicit user actions export data. Native wrappers invoke the operating
// system's Save dialog; the browser uses a regular download. No server.
function exportFile(blob, name) {
  if (globalThis.EvolyraAndroid) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onerror = reject;
      reader.onloadend = () => {
        try {
          globalThis.EvolyraAndroid.saveFile(name, blob.type || 'application/octet-stream', String(reader.result).split(',')[1]);
          resolve();
        } catch(e) { reject(e); }
      };
      reader.readAsDataURL(blob);
    });
  }
  const a = document.createElement('a'), url = URL.createObjectURL(blob);
  a.download = name;
  a.href = url;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 30000);
  return Promise.resolve();
}

function saveStatus(ok) {
  const el = document.querySelector('#saveInfo');
  if (!el) return;
  el.textContent = ok ? 'Private planner · Saved on this device' : 'Storage unavailable or full. Export a backup to keep changes.';
  el.classList.toggle('negative', !ok);
}
function printPlanner() {
  if(globalThis.EvolyraAndroid) globalThis.EvolyraAndroid.printPage();
  else if(globalThis.chrome?.webview) globalThis.chrome.webview.postMessage({ type:'print' });
  else window.print();
}
if ('serviceWorker' in navigator && !globalThis.EvolyraAndroid && !globalThis.chrome?.webview && location.protocol !== 'file:') {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
}
