// Google Drive appDataFolder adapter, sharing the encrypted immutable revision protocol.
const EvolyraGoogleProvider=(()=>{
  const transport=EvolyraCloudProvider,native=transport.native,android=!!globalThis.EvolyraAndroid;
  const client=android?EVOLYRA_CLOUD_CONFIG.googleAndroidClientId:native?EVOLYRA_CLOUD_CONFIG.googleDesktopClientId:EVOLYRA_CLOUD_CONFIG.googleWebClientId;
  const enabled=/^[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$/.test(client||'');
  const dataScope='https://www.googleapis.com/auth/drive.appdata',emailScope='https://www.googleapis.com/auth/userinfo.email';
  const drive='https://www.googleapis.com/drive/v3',upload='https://www.googleapis.com/upload/drive/v3/files',userinfo='https://openidconnect.googleapis.com/v1/userinfo';
  const secret=()=>Array.from(crypto.getRandomValues(new Uint8Array(32)),x=>x.toString(16).padStart(2,'0')).join('');
  async function authWeb(active){
    const state=secret();
    const url=new URL('google-auth.html',location.href);url.hash=new URLSearchParams({state,client}).toString();
    const popup=window.open(url.href,'EvolyraGoogleLogin','popup,width=560,height=680');
    if(!popup)throw Error('Allow the Google sign-in popup and try again.');
    try{return await new Promise((resolve,reject)=>{
      const finish=(err,v)=>{clearInterval(timer);window.removeEventListener('message',receive);err?reject(err):resolve(v)};
      const receive=e=>{if(e.source!==popup||e.origin!==location.origin||e.data?.type!=='evolyraGoogleOAuth'||e.data.state!==state)return;finish(null,e.data.token)};
      window.addEventListener('message',receive);
      const start=Date.now(),timer=setInterval(()=>{if(!active()||popup.closed||Date.now()-start>300000)finish(Error('Google sign-in cancelled or expired.'))},500);
    })}finally{popup.close()}
  }
  async function connect(active){
    if(!enabled)throw Error('Google OAuth client ID is not registered for this platform.');
    let creds=native?JSON.parse((await transport.nativeCall('googleAuth',{client},330000)).body):await authWeb(active);
    let expires=Date.now()+Math.max(0,Math.min(Number(creds.expires_in)||3600,3600))*1000,closed=false;
    const granted=String(creds.scope||'').split(/\s+/);
    if(!active()||!creds.access_token||!granted.includes(dataScope)||!granted.some(x=>x===emailScope||x==='email'))throw Error('Google did not grant the required Drive and email permissions.');
    async function authRequest(url,options={}){
      if(closed)throw Error('Google disconnected.');
      // Browser and Android access tokens are short lived, not silently renewed.
      // Desktop refresh tokens, when issued, remain only in this in-memory session.
      if(Date.now()>expires-60000){
        if(!native||android||!creds.refresh_token)throw Error('Google sign-in expired. Disconnect and reconnect Google Drive.');
        const form=new URLSearchParams({client_id:client,grant_type:'refresh_token',refresh_token:creds.refresh_token});
        const t=await transport.request('https://oauth2.googleapis.com/token',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:form.toString()});
        const next=JSON.parse(t.body);if(t.status!==200||!next.access_token||closed)throw Error('Reconnect Google Drive.');
        creds={...next,refresh_token:next.refresh_token||creds.refresh_token};expires=Date.now()+Math.min(Number(next.expires_in)||3600,3600)*1000;
      }
      const u=new URL(url);
      if(u.protocol!=='https:'||u.username||u.password||u.port||!(url===userinfo||u.hostname==='www.googleapis.com'&&(u.pathname.startsWith('/drive/v3/files')||u.pathname==='/upload/drive/v3/files')))throw Error('Unexpected Google endpoint.');
      const r=await transport.request(url,{...options,headers:{...options.headers,Authorization:'Bearer '+creds.access_token}});
      if(r.status<200||r.status>=300)throw Error('Google Drive request failed ('+r.status+'). Your local diary was not replaced.');
      return r;
    }
    const me=JSON.parse((await authRequest(userinfo)).body),email=String(me.email||'').trim().toLowerCase();
    if(!me.sub||me.email_verified!==true||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))throw Error('Google did not return a verified account email.');
    return {
      account:'google:'+me.sub,email,
      async list(){
        const files=[];let token='';
        for(let n=0;n<50;n++){
          const q=new URLSearchParams({spaces:'appDataFolder',fields:'nextPageToken,files(id,name,modifiedTime,size)',pageSize:'200'});
          if(token)q.set('pageToken',token);
          const page=JSON.parse((await authRequest(drive+'/files?'+q)).body);
          files.push(...(page.files||[]).map(f=>({...f,lastModifiedDateTime:f.modifiedTime})));
          if(files.length>10000)throw Error('Cloud revision history is too large. Export an encrypted backup.');
          token=page.nextPageToken;if(!token)return files;
        }throw Error('Cloud history enumeration incomplete.');
      },
      async download(file){
        if(!file.id||Number(file.size)>17000000)throw Error('Cloud revision exceeds size limit.');
        return (await authRequest(drive+'/files/'+encodeURIComponent(file.id)+'?alt=media')).body;
      },
      async upload(name,text){
        // A resumable create publishes the revision only after content is uploaded.
        // Never create an empty revision as a visible head while transferring data.
        const size=new TextEncoder().encode(text).length;
        if(size>17000000||size===0)throw Error('Cloud revision exceeds size limit.');
        const begin=await authRequest(upload+'?uploadType=resumable&fields=id,name,modifiedTime,size',{method:'POST',headers:{'Content-Type':'application/json; charset=UTF-8','X-Upload-Content-Type':'application/json','X-Upload-Content-Length':String(size)},body:JSON.stringify({name,parents:['appDataFolder'],mimeType:'application/json'})});
        const session=new URL(begin.location||'https://invalid.invalid');
        if(session.protocol!=='https:'||session.hostname!=='www.googleapis.com'||session.port||session.username||session.password||session.pathname!=='/upload/drive/v3/files'||!session.searchParams.get('upload_id'))throw Error('Google did not return a valid resumable upload session.');
        const r=await authRequest(session.href,{method:'PUT',headers:{'Content-Type':'application/json','Content-Range':'bytes 0-'+(size-1)+'/'+size},body:text});
        const file=JSON.parse(r.body);
        if(!file.id||file.name!==name)throw Error('Google upload did not confirm the revision. Reconcile before retrying.');
        return file;
      },
      disconnect(){closed=true;creds={}}
    };
  }
  return {enabled,connect};
})();
