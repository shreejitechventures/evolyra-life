// The approved diary UI uses one atomic local snapshot; IndexedDB avoids the
// ~5 MB localStorage quota for compressed photos and multi-sheet handwriting.
const diaryStorage = (() => {
  const dbName = 'evolyra-life-diary-v3', storeName = 'planner';
  const encoder = new TextEncoder(), decoder = new TextDecoder();
  let promise, chain = Promise.resolve(), account = null, session = 0;
  const normalize = email => String(email).trim().toLowerCase();
  const accountKey = email => 'account:' + email;
  const aad = email => encoder.encode('Evolyra-Life-local-vault-v1|' + email);
  function db() {
    return promise ??= new Promise((resolve, reject) => {
      const request = indexedDB.open(dbName, 1);
      request.onupgradeneeded = () => request.result.createObjectStore(storeName);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
      request.onblocked = () => reject(Error('Storage is blocked by another tab.'));
    });
  }
  async function get(key) {
    const d = await db();
    return new Promise((resolve, reject) => {
      const r = d.transaction(storeName).objectStore(storeName).get(key);
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(r.error);
    });
  }
  async function put(key, value, create = false) {
    const d = await db();
    return new Promise((resolve, reject) => {
      const t = d.transaction(storeName, 'readwrite'), store = t.objectStore(storeName);
      if (create) store.add(value, key); else store.put(value, key);
      t.oncomplete = resolve;
      t.onerror = () => reject(t.error);
      t.onabort = () => reject(t.error || Error('Save aborted'));
    });
  }
  async function derive(password, salt) {
    if(typeof password !== 'string'||password.length<12||password.length>1024)throw Error('Use a password of 12–1024 characters.');
    const material = await crypto.subtle.importKey('raw', encoder.encode(password), 'PBKDF2', false, ['deriveKey']);
    return crypto.subtle.deriveKey({name:'PBKDF2',salt,iterations:600000,hash:'SHA-256'},material,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);
  }
  async function seal(a, snapshot) {
    const iv=crypto.getRandomValues(new Uint8Array(12));
    const data=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:aad(a.email)},a.key,encoder.encode(JSON.stringify(snapshot)));
    return {version:1,salt:a.salt,iv,data};
  }
  async function unlockRecord(email, password) {
    const e=normalize(email), record=await get(accountKey(e));
    if(!record||record.version!==1||!(record.salt instanceof Uint8Array)||record.salt.length!==16||!(record.iv instanceof Uint8Array)||record.iv.length!==12||!(record.data instanceof ArrayBuffer))throw Error('Unable to unlock. Check the email and password on this device.');
    const key=await derive(password,record.salt);
    let snapshot;
    try { snapshot=JSON.parse(decoder.decode(await crypto.subtle.decrypt({name:'AES-GCM',iv:record.iv,additionalData:aad(e)},key,record.data))); }
    catch { throw Error('Unable to unlock. Check the email and password on this device.'); }
    return {account:{email:e,salt:record.salt,key},snapshot};
  }
  async function read() {
    const current=account;
    if(!current)return get('snapshot');
    const record=await get(accountKey(current.email));
    if(!record)throw Error('Missing account diary');
    return JSON.parse(decoder.decode(await crypto.subtle.decrypt({name:'AES-GCM',iv:record.iv,additionalData:aad(current.email)},current.key,record.data)));
  }
  function write(snapshot) {
    const copy = typeof structuredClone==='function'?structuredClone(snapshot):JSON.parse(JSON.stringify(snapshot)), current=account;
    const next = chain.catch(() => {}).then(async () => {
      if(current)await put(accountKey(current.email),await seal(current,copy));
      else await put('snapshot',copy);
    });
    chain = next;
    return next;
  }
  async function createAccount(email,password,snapshot,stillCurrent=()=>true) {
    const e=normalize(email);
    if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e)||e.length>254)throw Error('Enter a valid email address.');
    if(account)throw Error('Lock the current diary first.');
    if(await get(accountKey(e)))throw Error('An account with this email already exists on this device. Sign in instead.');
    const salt=crypto.getRandomValues(new Uint8Array(16)), key=await derive(password,salt), next={email:e,salt,key};
    const encrypted=await seal(next,snapshot);
    if(!stillCurrent())throw Error('Account creation cancelled.');
    await put(accountKey(e),encrypted,true);
    if(!stillCurrent())throw Error('Account created. Sign in to open it.');
    account=next;session++;
    return snapshot;
  }
  async function signIn(email,password,validate,stillCurrent=()=>true) {
    if(account)throw Error('Lock the current diary first.');
    const opened=await unlockRecord(email,password);
    if(!validate(opened.snapshot))throw Error('Invalid diary data. Your account has not been changed.');
    if(!stillCurrent())throw Error('Sign in cancelled.');
    account=opened.account;session++;
    return opened.snapshot;
  }
  async function lock() { await chain; account=null;session++; }
  function guestRead(){return get('snapshot')}
  return { read,write,guestRead,createAccount,signIn,lock,activeEmail:()=>account?.email||'',session:()=>session,pending:()=>chain };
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
