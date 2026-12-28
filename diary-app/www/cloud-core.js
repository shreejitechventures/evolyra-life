// Cloud revision protocol: append-only encrypted snapshots, never last-writer-wins.
const EvolyraCloudCore=(()=>{
  const encoder=new TextEncoder(), decoder=new TextDecoder(), prefix='evsync-v1-';
  const id=()=>Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('');
  const base64=bytes=>{let s='';for(let i=0;i<bytes.length;i+=16384)s+=String.fromCharCode(...bytes.subarray(i,i+16384));return btoa(s)};
  const bytes=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0));
  const keyId=/^[0-9a-f]{32}$/;
  const stable=v=>Array.isArray(v)?'['+v.map(stable).join(',')+']':v&&typeof v==='object'?'{'+Object.keys(v).sort().filter(k=>v[k]!==undefined).map(k=>JSON.stringify(k)+':'+stable(v[k])).join(',')+'}':JSON.stringify(v);
  function payload(snapshot){const x=structuredClone(snapshot);delete x.syncLocal;return x}
  async function hash(snapshot){const x=payload(snapshot);delete x.day;delete x.tab;delete x.sheetNo;return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',encoder.encode(stable(x)))),n=>n.toString(16).padStart(2,'0')).join('')}
  async function derive(password,salt){if(typeof password!=='string'||password.length<12||password.length>1024)throw Error('A cloud passphrase must have 12–1024 characters.');const material=await crypto.subtle.importKey('raw',encoder.encode(password),'PBKDF2',false,['deriveKey']);return crypto.subtle.deriveKey({name:'PBKDF2',salt,iterations:600000,hash:'SHA-256'},material,{name:'AES-GCM',length:256},false,['encrypt','decrypt'])}
  function filename(rev,parents){if(!keyId.test(rev)||parents.length>5||parents.some(p=>!keyId.test(p))||new Set(parents).size!==parents.length)throw Error('Invalid cloud revision');return prefix+rev+'-'+(parents.length?parents.join('.'):'root')+'.json'}
  function parse(name){const m=/^evsync-v1-([a-f0-9]{32})-(root|[a-f0-9]{32}(?:\.[a-f0-9]{32}){0,4})\.json$/.exec(name);if(!m)return null;const parents=m[2]==='root'?[]:m[2].split('.');if(parents.includes(m[1])||new Set(parents).size!==parents.length)throw Error('Invalid cloud revision history.');return {rev:m[1],parents,name}}
  function history(files){
    const map=new Map(), parents=new Set();
    for(const file of files){if(!String(file.name).startsWith(prefix))continue;const rev=parse(file.name);if(!rev||map.has(rev.rev))throw Error('Cloud history is ambiguous or damaged. Nothing was overwritten.');map.set(rev.rev,{...file,...rev});for(const parent of rev.parents)parents.add(parent)}
    for(const p of parents)if(!map.has(p))throw Error('A cloud revision is missing. Restore it before synchronization.');
    const remaining=new Map([...map].map(([k,v])=>[k,v.parents.length])),children=new Map();
    for(const [k,v] of map)for(const p of v.parents){if(!children.has(p))children.set(p,[]);children.get(p).push(k)}
    const queue=[...remaining].filter(([,n])=>!n).map(([k])=>k);let visited=0;
    for(let i=0;i<queue.length;i++){visited++;for(const c of children.get(queue[i])||[]){remaining.set(c,remaining.get(c)-1);if(!remaining.get(c))queue.push(c)}}
    if(visited!==map.size)throw Error('Cloud history contains a cycle.');
    return {map,heads:[...map.values()].filter(x=>!parents.has(x.rev)).sort((a,b)=>String(b.lastModifiedDateTime||'').localeCompare(String(a.lastModifiedDateTime||'')))};
  }
  function isAncestor(h,ancestor,rev){const pending=[rev],seen=new Set();while(pending.length){const x=pending.pop();if(x===ancestor)return true;if(!seen.has(x)){seen.add(x);pending.push(...(h.map.get(x)?.parents||[]))}}return false}
  function decision(h,anchor,localHash,account){
    const heads=h.heads;
    if(anchor&&anchor.account!==account)return 'different-account';
    if(!heads.length)return anchor?'missing-history':'first-upload';
    if(!anchor)return 'choose';
    if(heads.length!==1)return 'conflict';
    const head=heads[0];
    if(head.rev===anchor.rev)return localHash===anchor.hash?'same':'upload';
    if(!isAncestor(h,anchor.rev,head.rev))return 'conflict';
    return localHash===anchor.hash?'download':'conflict';
  }
  async function seal(snapshot,password,name,account){
    const raw=encoder.encode(JSON.stringify(payload(snapshot)));if(raw.length>12000000)throw Error('Diary exceeds the 12 MB cloud-sync limit. Export an encrypted backup instead.');
    const salt=crypto.getRandomValues(new Uint8Array(16)),iv=crypto.getRandomValues(new Uint8Array(12)),key=await derive(password,salt);
    const data=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:encoder.encode('EvolyraCloud1|'+account+'|'+name)},key,raw);
    return JSON.stringify({format:1,salt:base64(salt),iv:base64(iv),data:base64(new Uint8Array(data))})
  }
  async function unseal(text,password,name,account,validate){
    if(typeof text!=='string'||text.length>17000000)throw Error('Cloud file too large.');
    try{const x=JSON.parse(text),salt=bytes(x.salt),iv=bytes(x.iv),data=bytes(x.data);
      if(x.format!==1||salt.length!==16||iv.length!==12)throw Error();
      const key=await derive(password,salt),plain=await crypto.subtle.decrypt({name:'AES-GCM',iv,additionalData:encoder.encode('EvolyraCloud1|'+account+'|'+name)},key,data),snapshot=JSON.parse(decoder.decode(plain));
      if(!validate(snapshot)||snapshot.syncLocal!==undefined)throw Error();
      return snapshot;
    }catch{throw Error('Unable to decrypt this cloud diary. Check the cloud passphrase; no data was replaced.')}
  }
  return {id,hash,filename,parse,history,decision,seal,unseal,payload,isAncestor};
})();
if(typeof module!=='undefined')module.exports=EvolyraCloudCore;
