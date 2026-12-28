// Explicit personal Microsoft account OAuth. No company backend and no client secret.
const EvolyraCloudProvider=(()=>{
  const client=EVOLYRA_CLOUD_CONFIG.microsoftClientId;
  const enabled=/^[a-f0-9-]{36}$/i.test(client);
  const native=!!(globalThis.EvolyraAndroid||globalThis.chrome?.webview);
  const authority='https://login.microsoftonline.com/consumers/oauth2/v2.0';
  const graph='https://graph.microsoft.com/v1.0';
  const scope='openid profile email offline_access User.Read Files.ReadWrite.AppFolder';
  const pending=new Map();let sequence=0;
  globalThis.evolyraCloudResponse=(result)=>{const p=pending.get(result.id);if(p){pending.delete(result.id);clearTimeout(p.timeout);p.resolve(result)}};
  if(globalThis.chrome?.webview)chrome.webview.addEventListener('message',e=>{if(e.data?.type==='cloudResponse')globalThis.evolyraCloudResponse(e.data)});
  function safeDownload(url){const u=new URL(url);return u.protocol==='https:'&&!u.username&&!u.password&&!u.port&&(['onedrive.live.com','api.onedrive.com'].includes(u.hostname)||/(^|\.)(1drv\.com|onedrive\.com|storage\.live\.com|sharepoint\.com)$/.test(u.hostname))}
  function nativeCall(type,fields,timeoutMs=90000){
    const id=String(++sequence);
    return new Promise((resolve,reject)=>{
      const timeout=setTimeout(()=>{pending.delete(id);reject(Error('Cloud request timed out.'))},timeoutMs);
      pending.set(id,{resolve,reject,timeout});
      const message={type,id,...fields};
      try{
        if(globalThis.EvolyraAndroid){
          if(type==='googleAuth')EvolyraAndroid.googleAuth(JSON.stringify(message));
          else EvolyraAndroid.cloudRequest(JSON.stringify(message));
        }else chrome.webview.postMessage(message);
      }catch{clearTimeout(timeout);pending.delete(id);reject(Error('Cloud connection unavailable.'))}
    }).then(r=>{if(r.error)throw Error(type==='googleAuth'?'Google sign-in was cancelled or unavailable. Check your registered client and try again.':'Cloud connection unavailable. Try again online.');return r});
  }
  async function request(url,{method='GET',headers={},body}={}){
    if(native)return nativeCall('cloudRequest',{url,method,headers,body:body??''});
    const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),90000);
    try{
      const r=await fetch(url,{method,headers,body,cache:'no-store',credentials:'omit',redirect:'error',signal:controller.signal,referrerPolicy:'no-referrer'});
      const length=Number(r.headers.get('Content-Length'));if(length>17000000)throw Error('Cloud response too large.');
      if(!r.body)return {status:r.status,body:'',location:r.headers.get('Location')||''};
      const reader=r.body.getReader(),chunks=[];let size=0;
      while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>17000000){await reader.cancel();throw Error('Cloud response too large.')}chunks.push(value)}
      const joined=new Uint8Array(size);let offset=0;for(const b of chunks){joined.set(b,offset);offset+=b.length}
      return {status:r.status,body:new TextDecoder().decode(joined),location:r.headers.get('Location')||''};
    }finally{clearTimeout(timer)}
  }
  async function token(form){const r=await request(authority+'/token',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({...form,client_id:client}).toString()});return JSON.parse(r.body)}
  const secret=()=>Array.from(crypto.getRandomValues(new Uint8Array(32)),x=>x.toString(16).padStart(2,'0')).join('');
  const b64url=b=>btoa(String.fromCharCode(...b)).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');
  async function authWeb(active){
    // Open synchronously from user gesture, then complete PKCE in the popup.
    const popup=window.open('about:blank','EvolyraMicrosoftLogin','popup,width=560,height=720');
    if(!popup)throw Error('Allow sign-in popups and try again.');
    const state=secret(),verifier=secret(),redirect=location.origin+new URL('oauth-callback.html',location.href).pathname;
    try{
      const challenge=b64url(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(verifier))));
      const code=await new Promise((resolve,reject)=>{
        const done=(err,v)=>{clearInterval(timer);window.removeEventListener('message',receive);err?reject(err):resolve(v)};
        const receive=e=>{if(e.origin!==location.origin||e.source!==popup||e.data?.type!=='evolyraOAuth'||e.data.state!==state)return;done(e.data.code?null:Error('Microsoft sign-in declined.'),e.data.code)};
        window.addEventListener('message',receive);
        const start=Date.now(),timer=setInterval(()=>{if(!active()||popup.closed||Date.now()-start>300000)done(Error('Sign-in cancelled.'))},500);
        popup.location.href=authority+'/authorize?'+new URLSearchParams({client_id:client,response_type:'code',redirect_uri:redirect,response_mode:'query',scope,state,code_challenge:challenge,code_challenge_method:'S256',prompt:'select_account'});
      });
      return token({grant_type:'authorization_code',code,redirect_uri:redirect,code_verifier:verifier,scope});
    }finally{popup.close()}
  }
  async function authNative(active,onCode){
    const r=await request(authority+'/devicecode',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({client_id:client,scope}).toString()});
    if(r.status!==200)throw Error('Microsoft device sign-in is unavailable for this app registration.');
    const d=JSON.parse(r.body),deadline=Date.now()+d.expires_in*1000;
    if(!d.device_code||!d.user_code||!/^https:\/\/(microsoft\.com\/devicelogin|www\.microsoft\.com\/devicelogin|login\.microsoftonline\.com\/common\/oauth2\/deviceauth)(?:[/?#]|$)/.test(d.verification_uri))throw Error('Unexpected device sign-in response.');
    onCode(d.user_code,d.verification_uri);
    let delay=Math.max(5,d.interval||5)*1000;
    while(active()&&Date.now()<deadline){
      await new Promise(r=>setTimeout(r,delay));if(!active())break;
      const t=await token({grant_type:'urn:ietf:params:oauth:grant-type:device_code',device_code:d.device_code});
      if(t.access_token)return t;
      if(t.error==='slow_down'){delay+=5000;continue}
      if(t.error!=='authorization_pending')throw Error('Microsoft sign-in was cancelled or expired.');
    }
    throw Error('Microsoft sign-in expired or was cancelled.');
  }
  function external(url){if(!/^https:\/\/(microsoft\.com\/devicelogin|www\.microsoft\.com\/devicelogin|login\.microsoftonline\.com\/common\/oauth2\/deviceauth)(?:[/?#]|$)/.test(url))return;if(globalThis.EvolyraAndroid)EvolyraAndroid.openCloudLogin(url);else if(globalThis.chrome?.webview)chrome.webview.postMessage({type:'openCloudLogin',url})}
  async function connect(active,onCode=()=>{}){
    if(!enabled)throw Error('Microsoft public client ID has not been configured by the publisher.');
    let creds=await (native?authNative(active,onCode):authWeb(active));
    if(!active()||!creds.access_token)throw Error('Microsoft sign-in failed or was cancelled.');
    let expires=Date.now()+Number(creds.expires_in||3600)*1000, disconnected=false;
    async function graphRequest(path,options={}){
      if(disconnected)throw Error('Cloud disconnected.');
      if(Date.now()>expires-60000){if(!creds.refresh_token)throw Error('Reconnect to Microsoft.');const next=await token({grant_type:'refresh_token',refresh_token:creds.refresh_token,scope});if(!next.access_token||disconnected)throw Error('Reconnect to Microsoft.');creds={...next,refresh_token:next.refresh_token||creds.refresh_token};expires=Date.now()+Number(next.expires_in||3600)*1000}
      const url=path.startsWith('https://')?path:graph+path;
      if(!url.startsWith(graph+'/'))throw Error('Unexpected provider endpoint.');
      const r=await request(url,{...options,headers:{...options.headers,Authorization:'Bearer '+creds.access_token}});
      if(r.status<200||r.status>=300)throw Error('OneDrive request failed ('+r.status+'). Your local diary is unchanged.');
      return JSON.parse(r.body);
    }
    const me=await graphRequest('/me?$select=id,mail,userPrincipalName');
    const email=String(me.mail||me.userPrincipalName||'').trim().toLowerCase();
    if(!me.id||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))throw Error('Microsoft did not return an account email.');
    const folder=await graphRequest('/me/drive/special/approot');
    if(!folder.id)throw Error('Unable to open your personal OneDrive app folder.');
    const root='/me/drive/items/'+encodeURIComponent(folder.id);
    return {account:'microsoft:'+me.id,email,
      async list(){let url=root+'/children?$select=id,name,lastModifiedDateTime,size&$top=200',files=[];for(let i=0;url&&i<50;i++){const page=await graphRequest(url);files.push(...(page.value||[]));url=page['@odata.nextLink'];if(files.length>10000)throw Error('Cloud revision history is too large. Export a backup.')}if(url)throw Error('Cloud history enumeration incomplete.');return files},
      async download(file){const item=await graphRequest('/me/drive/items/'+encodeURIComponent(file.id)+'?$select=id,@microsoft.graph.downloadUrl,size');const url=item['@microsoft.graph.downloadUrl'];if(!url||!safeDownload(url)||item.size>17000000)throw Error('Unexpected OneDrive download location or size.');const r=await request(url);if(r.status!==200)throw Error('Could not download encrypted revision.');return r.body},
      async upload(name,text){return graphRequest(root+':/'+encodeURIComponent(name)+':/content',{method:'PUT',headers:{'Content-Type':'application/octet-stream','If-None-Match':'*'},body:text})},
      disconnect(){disconnected=true;creds={}}
    };
  }
  return {enabled,native,connect,external,request,nativeCall};
})();
