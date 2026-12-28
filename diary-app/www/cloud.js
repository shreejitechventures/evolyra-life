// Cloud connection is opt-in and exists only while a local encrypted account is unlocked.
const diaryCloud=(()=>{
  const core=EvolyraCloudCore,provider=EvolyraCloudProvider,google=EvolyraGoogleProvider;
  const available=provider.enabled||google.enabled;
  const providerName=()=>connection?.account.startsWith('google:')?'Google':'Microsoft';
  let connection=null,passphrase='',timer=null,busy=false,transportEpoch=0,status='Not connected',conflict=null,rebindNeeded=false,verifiedHeads=new Set();
  const active=()=>connection&&diaryStorage.activeEmail()===connection.email&&st;
  const snapshot=()=>structuredClone(st);
  const detail=()=>$('#cloudStatus');
  function setStatus(text){status=text;if(detail())detail().textContent=text;const el=$('#cloudIndicator');if(el)el.textContent=text}
  function disconnect(){transportEpoch++;connection?.disconnect();connection=null;passphrase='';conflict=null;rebindNeeded=false;verifiedHeads.clear();clearInterval(timer);timer=null;setStatus('Not connected');}
  function button(){return b('cloudPanel','Personal cloud sync','tool gap')}
  function info(){return '<div class="light gap"><b>Personal cloud sync</b><p class="muted" id="cloudIndicator">'+esc(status)+'</p>'+button()+'</div>'}
  async function persistAnchor(rev,hash,account,epoch){
    if(epoch!==transportEpoch||!active())throw Error('Cloud session ended.');
    st.syncLocal={rev,hash,account};await diaryStorage.write(st);
  }
  function canPull(generation,epoch,manual){
    return epoch===transportEpoch&&active()&&saveGeneration===generation&&!welcomeBusy&&
      (!modal.open||(manual&&!!$('#cloudPanelBody')))&&!(!manual&&document.activeElement?.matches('input,textarea,[contenteditable=true]'));
  }
  async function applyRemote(remote,revision,hash,epoch,generation,manual){
    if(!canPull(generation,epoch,manual))throw Error('Diary changed while downloading. Retry when you finish editing.');
    const current=st;remote.day=current.day;remote.tab=current.tab;remote.syncLocal={rev:revision,hash,account:connection.account};
    st=remote;
    try{await diaryStorage.write(st)}catch(e){if(st===remote)st=current;throw e}
    if(epoch!==transportEpoch||!active())return;
    if(document.body.classList.contains('welcomeMode')){selectedCover=st.cover;welcomeRender()}else{initDiary();render()}
  }
  async function readCloud(head,epoch){
    const c=connection,p=passphrase,text=await c.download(head);
    if(epoch!==transportEpoch||!active())throw Error('Cloud session ended.');
    const remote=await core.unseal(text,p,head.name,c.account,validBackup);
    verifiedHeads.add(head.rev);return remote;
  }
  async function upload(local,heads,epoch){
    const c=connection,p=passphrase,rev=core.id(),name=core.filename(rev,heads.map(x=>x.rev)),hash=await core.hash(local),data=await core.seal(local,p,name,c.account);
    if(epoch!==transportEpoch||!active())throw Error('Cloud session ended.');
    await c.upload(name,data);
    if(epoch!==transportEpoch||!active())return;
    verifiedHeads.add(rev);await persistAnchor(rev,hash,c.account,epoch);
    setStatus('Encrypted cloud copy saved · '+new Date().toLocaleTimeString());
  }
  async function run(manual=false,choice=null){
    if(!active()||!passphrase||busy)return;
    if(!manual&&(document.hidden||modal.open||document.activeElement?.matches('input,textarea,[contenteditable=true]')))return;
    busy=true;const epoch=transportEpoch;setStatus('Checking encrypted cloud revisions…');
    try{
      await diaryStorage.pending();if(epoch!==transportEpoch||!active())return;
      const local=snapshot(),generation=saveGeneration,c=connection,h=core.history(await c.list()),hash=await core.hash(local);
      if(epoch!==transportEpoch||!active())return;
      let action=core.decision(h,local.syncLocal,hash,c.account);
      rebindNeeded=action==='different-account';
      if(rebindNeeded){conflict=null;setStatus('This diary is linked to another cloud identity. Export a backup and confirm switching providers below.');return}
      // Before allowing a new revision, prove the passphrase can decrypt every current head.
      for(const head of h.heads){if(!verifiedHeads.has(head.rev))await readCloud(head,epoch)}
      if(epoch!==transportEpoch||!active())return;
      if(choice){
        if(!conflict||conflict.heads.map(x=>x.rev).sort().join(',')!==h.heads.map(x=>x.rev).sort().join(','))throw Error('Cloud versions changed. Review the refreshed list before choosing.');
        if(choice==='keepLocal'){
          if(action==='different-account'||action==='missing-history')throw Error('Disconnect and choose the correct account. No data changed.');
          await upload(local,h.heads,epoch);conflict=null;return;
        }
        const head=h.heads.find(x=>x.rev===choice);
        if(!head)throw Error('That cloud revision is no longer current.');
        const remote=await readCloud(head,epoch),remoteHash=await core.hash(remote);
        if(!canPull(generation,epoch,true))throw Error('Diary changed. Try again.');
        // Preserve current data: first save encrypted local conflict copy as an independent revision,
        // unless it is exactly the chosen cloud version. Existing cloud revisions are never deleted.
        if(hash!==remoteHash){
          const rescue=core.id(),name=core.filename(rescue,[]),data=await core.seal(local,passphrase,name,c.account);
          if(epoch!==transportEpoch||!active())throw Error('Cloud session ended.');
          await c.upload(name,data);
          const merged=core.id(),parents=[...h.heads.map(v=>v.rev),rescue],name2=core.filename(merged,parents),data2=await core.seal(remote,passphrase,name2,c.account);
          if(!canPull(generation,epoch,true))throw Error('A local recovery revision was retained. Retry after editing.');
          await c.upload(name2,data2);await applyRemote(remote,merged,remoteHash,epoch,generation,true);
        }else if(h.heads.length>1){await upload(local,h.heads,epoch)}
        else await applyRemote(remote,head.rev,remoteHash,epoch,generation,true);
        conflict=null;setStatus('Cloud version opened. Previous revisions retained.');return;
      }
      if(action==='same'){conflict=null;setStatus('In sync · '+new Date().toLocaleTimeString());return}
      if(action==='upload'){await upload(local,h.heads,epoch);conflict=null;return}
      if(action==='download'){
        const head=h.heads[0],remote=await readCloud(head,epoch),remoteHash=await core.hash(remote);
        await applyRemote(remote,head.rev,remoteHash,epoch,generation,manual);conflict=null;setStatus('Updated from your cloud');return;
      }
      if(action==='different-account'||action==='missing-history'){conflict=null;setStatus(action==='different-account'?'This local diary is linked to a different cloud identity.':'Prior cloud history is missing. Export a backup; no new revision created.');return}
      conflict={heads:h.heads,action};
      setStatus(action==='first-upload'?'Ready for first encrypted backup — confirm below.':'Cloud and device need review. No version has been overwritten.');
    }catch(e){if(epoch===transportEpoch)setStatus(e.message||'Cloud sync could not complete. Local data is safe.')}
    finally{busy=false;if(epoch===transportEpoch&&modal.open&&$('#cloudPanelBody')&&!$('#cloudConnectForm'))renderPanel()}
  }
  function renderPanel(){
    let content='<p id="cloudStatus" role="status">'+esc(status)+'</p>';
    if(!connection){
      content+='<p>Use your own Google Drive or Microsoft OneDrive account. A separate cloud passphrase encrypts your diary before upload. Only the app-specific folder is requested; the two providers are alternatives, not simultaneous destinations.</p>';
      content+=google.enabled?b('cloudConnectGoogle','Continue with Google','btn'):'<div class="light"><b>Google Drive</b><p class="muted">Publisher OAuth registration pending for this platform.</p></div>';
      content+=provider.enabled?b('cloudConnect','Connect Microsoft account','btn'):'<div class="light"><b>Microsoft OneDrive</b><p class="muted">Publisher OAuth registration pending.</p></div>';
      if(!available)content+='<p>Offline diary and encrypted file backups remain available.</p>';
    }
    else if(!diaryStorage.activeEmail()){content+='<p>'+providerName()+' account verified: <b>'+esc(connection.email)+'</b></p><p>Create or unlock its encrypted local diary. The local password protects this device; it is never sent to the provider.</p>'+b('cloudLocalSignIn','Unlock existing local diary','btn')+b('cloudLocalCreate','Create local diary on this device','tool')+b('cloudDisconnect','Disconnect cloud','tool');}
    else {
      content+='<p>'+providerName()+' account: <b>'+esc(connection.email)+'</b></p><p class="muted">Sync runs every 60 seconds while this diary is unlocked, connected and not being edited. Reconnect and enter your cloud passphrase after closing the app.</p>';
      if(!passphrase)content+='<form id="cloudConnectForm" class="formgrid"><label>Cloud passphrase<input name="passphrase" type="password" minlength="12" maxlength="1024" autocomplete="new-password" required></label><label>Confirm passphrase<input name="confirmation" type="password" minlength="12" maxlength="1024" autocomplete="new-password" required></label><p class="muted">Use the same passphrase on every device. We cannot recover it.</p><p role="alert"></p><button class="btn" type="submit">Unlock cloud sync</button></form>';
      else{
        content+=b('cloudSyncNow','Sync now','btn');
        if(rebindNeeded)content+=b('cloudRebind','Switch this diary to the connected provider','tool');
        if(conflict)content+='<div class="light"><p>Choose deliberately. Existing revisions remain in your personal cloud app folder. Export a separate backup before resolving conflicts.</p>'+b('cloudKeep',conflict.action==='first-upload'?'Save first encrypted cloud copy':'Keep this device’s version','tool')+conflict.heads.map((h,i)=>b('cloudUse:'+h.rev,'Use cloud version '+(i+1)+' · '+esc(String(h.lastModifiedDateTime||h.rev.slice(0,8))),'tool')).join('')+'</div>';
      }
      content+=b('cloudDisconnect','Disconnect cloud','tool');
    }
    openBox('Personal cloud sync','<div id="cloudPanelBody" class="formgrid">'+content+'</div>');
    const f=$('#cloudConnectForm');
    if(f)f.onsubmit=e=>{
      e.preventDefault();e.stopPropagation();
      if(f.elements.passphrase.value!==f.elements.confirmation.value){f.querySelector('[role=alert]').textContent='Passphrases do not match.';return;}
      passphrase=f.elements.passphrase.value;f.elements.passphrase.value='';f.elements.confirmation.value='';renderPanel();clearInterval(timer);timer=setInterval(()=>run(false),60000);run(true);
    };
  }
  async function signIn(selected=provider){
    if(!selected.enabled||busy)return;
    busy=true;const epoch=++transportEpoch,session=diaryStorage.session();
    const current=()=>epoch===transportEpoch&&session===diaryStorage.session()&&modal.open&&!!$('#cloudPanelBody');
    try {
      // Connect must open its popup directly from the user's gesture.
      const auth=selected.connect(current,(code,url)=>{if(current()){$('#cloudPanelBody').innerHTML='<p>Open Microsoft’s official sign-in page and enter this temporary code:</p><h2>'+esc(code)+'</h2><p>Only enter this code on the Microsoft page after checking the Evolyra Life app name.</p>'+b('cloudLoginBrowser','Open Microsoft sign-in','btn')+b('close','Cancel','tool');$('#cloudPanelBody').dataset.url=url}});
      setStatus(selected===google?'Waiting for Google sign-in in your browser or device…':'Waiting for Microsoft sign-in…');
      const c=await auth;
      if(!current()){c.disconnect();return}
      if(diaryStorage.activeEmail()&&c.email!==diaryStorage.activeEmail()){c.disconnect();throw Error('The cloud account email does not match this local diary. Sign in to the matching local diary first.')}
      connection=c;setStatus(providerName()+' account verified');renderPanel();
    }catch(e){if(current()){setStatus(e.message||'Sign-in failed.');renderPanel()}}
    finally{busy=false}
  }
  function action(k,n){
    switch(k){
      case 'cloudPanel':renderPanel();return true;
      case 'cloudConnect':signIn();return true;
      case 'cloudConnectGoogle':signIn(google);return true;
      case 'cloudRebind':if(active()&&rebindNeeded&&!busy&&confirm('Switch cloud providers? Your old cloud copies will remain. Export a separate backup before continuing.')){const old=st.syncLocal,current=st,epoch=transportEpoch;busy=true;delete st.syncLocal;diaryStorage.write(st).then(()=>{busy=false;rebindNeeded=false;if(epoch===transportEpoch)run(true)}).catch(()=>{busy=false;if(st===current)st.syncLocal=old;setStatus('Local storage error. Reopen the diary.')})}return true;
      case 'cloudLocalSignIn':if(connection&&!diaryStorage.activeEmail())accountForm(false,connection.email);return true;
      case 'cloudLocalCreate':if(connection&&!diaryStorage.activeEmail())accountForm(true,connection.email);return true;
      case 'cloudLoginBrowser':provider.external($('#cloudPanelBody')?.dataset.url||'');return true;
      case 'cloudSyncNow':run(true);return true;
      case 'cloudKeep':if(confirm('Continue using this device’s diary and retain existing cloud revisions?'))run(true,'keepLocal');return true;
      case 'cloudUse':if(confirm('Open this cloud version? Your existing local diary will be preserved as an encrypted recovery revision before replacement.'))run(true,n);return true;
      case 'cloudDisconnect':disconnect();renderPanel();return true;
      default:return false;
    }
  }
  function afterUnlock(){if(connection){if(connection.email!==diaryStorage.activeEmail())disconnect();else renderPanel()}}
  return {button,info,action,disconnect,afterUnlock,enabled:available};
})();
