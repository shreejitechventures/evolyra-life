// Cover selection and local account onboarding. No email or passwords leave
// the device; an email is a local account label, not verified provider identity.
let selectedCover=0,coverExplicit=false,welcomeGuest=null,welcomeBusy=false;
const coverThemes=['Sage','Linen','Night','Rose','Lavender','Sage','Sage','Night'];
function safeCopy(value){return typeof structuredClone==='function'?structuredClone(value):JSON.parse(JSON.stringify(value))}
function coverPreview(i){
  const year=Math.max(2027,new Date().getFullYear());
  return '<div class="cover c'+i+'"><div><span>EVOLYRA LIFE</span><strong>'+year+'</strong><em>My diary</em><small>'+esc(coverNames[i])+'</small></div></div>';
}
function welcomeRender(){
  const active=diaryStorage.activeEmail(),accountOpen=!!active;
  document.body.classList.add('welcomeMode');document.body.classList.remove('focusMode');document.body.dataset.theme='Sage';delete document.body.dataset.page;
  $('#top').innerHTML='<span class="welcomePrivate">Private · Offline ready</span>';
  $('#book').innerHTML='<main class="welcomeDesk"><section class="welcomePaper"><div class="welcomeIntro"><div class="kicker">Your life, your story</div><h1>Choose your diary.</h1><p class="muted">Pick a cover to make your planner yours. You can change it anytime.</p></div><div class="welcomeCovers" role="group" aria-label="Diary cover choices">'+coverNames.map((name,i)=>'<button type="button" class="welcomeCover '+(selectedCover===i?'chosen':'')+'" data-a="welcomeCover:'+i+'" aria-pressed="'+(selectedCover===i)+'" aria-label="'+esc(name)+' diary">'+coverPreview(i)+'<span>'+esc(name)+(selectedCover===i?' ✓':'')+'</span></button>').join('')+'</div><p class="welcomeChoice">Selected: <b>'+esc(coverNames[selectedCover])+'</b></p></section><section class="welcomePaper welcomeAccount"><h2>'+(accountOpen?'Your diary is unlocked':'Open your diary')+'</h2>'+(accountOpen?'<div class="paper"><b>'+esc(active)+'</b><p class="muted gap">Your encrypted account is unlocked on this device.</p></div>'+b('welcomeOpen','Open my diary','btn welcomeButton')+b('welcomeHome','Lock / switch account','tool welcomeButton'):'<p class="muted">Use the planner freely offline, or sign in to a password-encrypted local account.</p>'+b('welcomeGuest','Continue offline','btn welcomeButton')+b('welcomeSignIn','Sign in with email (local)','tool welcomeButton')+(diaryCloud.enabled?b('cloudPanel','Sign in with cloud','btn welcomeButton'):'')+b('welcomeCreate','Create private account','tool welcomeButton')+'<small class="welcomeHint">Email identifies your account on this device only. No company server, email verification or online password recovery.</small>')+'<div class="welcomeDivider"></div><h2>Backup & restore</h2><p class="muted">'+(accountOpen?'Save this account’s encrypted diary to your own cloud folder or restore a backup into it.':'Restore an encrypted backup from your Google Drive, OneDrive, iCloud or device. Sign in first to restore into an account.')+'</p>'+b('welcomeBackup','Save encrypted backup','tool welcomeButton')+b('welcomeRestore','Restore existing backup','tool welcomeButton')+'<small class="welcomeHint">Choose your cloud provider in the device’s file picker or upload the downloaded backup yourself. Use Personal cloud sync to connect a registered Google or Microsoft account; manual backups remain available.</small><div class="welcomeDivider"></div><div class="row wraprow">'+b('productionInfo','Privacy & help','tool')+diaryCloud.button()+(accountOpen?b('deleteLocalAccount','Delete local account','tool'):'')+'</div><small class="welcomeHint">Evolyra Life 1.2.0 · Shreeji Tech Ventures</small></section></main>';
  saveStatus(true);
}
function applyCover(snapshot){
  if(coverExplicit){snapshot.cover=selectedCover;snapshot.theme=coverThemes[selectedCover]}
  return snapshot;
}
function activatePlanner(){
  if(!st)return;
  applyCover(st);coverExplicit=false;
  // This is a diary selection, not a calendar date change.
  initDiary();render();window.scrollTo(0,0);
}
async function startWelcome(){
  try {
    const stored=await diaryStorage.guestRead();
    if(stored!==undefined){if(!validBackup(stored))throw Error('Invalid saved diary');welcomeGuest=stored}
    else{
      let previous;try{previous=JSON.parse(localStorage.getItem(key))}catch{}
      welcomeGuest=validBackup(previous)?previous:freshState();
    }
    selectedCover=welcomeGuest.cover;coverExplicit=false;welcomeRender();
  }catch(e){$('#book').textContent='Could not open your saved diary. Your data has not been replaced. Reopen the app or free device storage.';saveStatus(false)}
}
async function showWelcome(){
  if(welcomeBusy)return;welcomeBusy=true;
  try{
    // A failed save is not silently discarded; let the user back it up first.
    if(st){await diaryStorage.write(st);await diaryStorage.pending()}
    diaryCloud.disconnect();await diaryStorage.lock();
    st=undefined;tx=[];formAction=null;redoHistory.clear();hide=false;zen=false;
    if(modal.open)modal.close();modal.innerHTML='';
    $('#book').replaceChildren();$('#top').replaceChildren();
    await startWelcome();window.scrollTo(0,0);
  }catch(e){msg('Could not save this diary. Export a backup before locking.');saveStatus(false)}
  finally{welcomeBusy=false}
}
function accountForm(create,fixedEmail=''){
  if(welcomeBusy||diaryStorage.activeEmail())return;
  openBox(create?'Create private account':'Sign in to your diary','<form id="accountForm" class="formgrid"><p class="muted">'+(create?'Your email is used as a local account name. Your diary is encrypted using your password. Keep a backup; passwords cannot be reset by Evolyra.':'Unlock a diary account previously created on this device. On a new device, create the account and restore your encrypted backup.')+'</p><label>Email address<input type="email" name="email" autocomplete="username" maxlength="254" required></label><label>Password<input type="password" name="password" autocomplete="'+(create?'new-password':'current-password')+'" minlength="12" maxlength="1024" required placeholder="At least 12 characters"></label>'+(create?'<label>Confirm password<input type="password" name="confirm" autocomplete="new-password" minlength="12" maxlength="1024" required></label><label class="row"><input type="checkbox" name="copy">Copy my offline diary (the original offline copy will remain)</label>':'')+'<div role="alert"></div><button type="submit" class="btn">'+(create?'Create encrypted diary':'Unlock diary')+'</button></form>');
  const f=$('#accountForm');if(fixedEmail){f.elements.email.value=fixedEmail;f.elements.email.readOnly=true;}
  f.onsubmit=async e=>{
    e.preventDefault();e.stopPropagation();if(welcomeBusy)return;
    const email=f.elements.email.value,password=f.elements.password.value,alert=f.querySelector('[role=alert]'),submit=f.querySelector('[type=submit]');
    if(create&&password!==f.elements.confirm.value){alert.textContent='Passwords do not match.';return}
    welcomeBusy=true;submit.disabled=true;alert.textContent=create?'Encrypting your diary…':'Unlocking…';
    const current=()=>f.isConnected&&modal.open;
    try{
      let data;
      if(create){
        const initial=applyCover(f.elements.copy.checked&&welcomeGuest?safeCopy(welcomeGuest):freshState());
        data=await diaryStorage.createAccount(email,password,initial,current)
      }else data=await diaryStorage.signIn(email,password,validBackup,current);
      if(!current())return;
      st=data;if(coverExplicit){applyCover(st);await diaryStorage.write(st)}else selectedCover=st.cover;
      coverExplicit=false;modal.close();modal.innerHTML='';welcomeRender();msg(create?'Private diary created':'Diary unlocked');diaryCloud.afterUnlock();
    }catch(err){if(current())alert.textContent=err.message||'Unable to open the diary.'}
    finally{welcomeBusy=false;submit.disabled=false;f.elements.password.value='';if(create)f.elements.confirm.value=''}
  }
}
function welcomeAction(k,n,d,i){
  if(diaryCloud.action(k,n))return true;
  switch(k){
    case 'productionInfo':
      openBox('Privacy & help','<div class="formgrid"><b>Evolyra Life 1.2.0 · Free planner</b><p>By Shreeji Tech Ventures.</p><p>Diary entries, photos, finances, health records and notes stay on your device. Offline diaries are not encrypted by the app. Private local accounts are password-encrypted; email is a local label, not an online account. We do not operate a diary-data server.</p><p>Keep encrypted backups using your own cloud storage. Backup files are transferred only by your chosen file provider. No local password or cloud passphrase recovery. Optional Google Drive/OneDrive sync needs the registered publisher client ID and uses encrypted revisions only. Clearing app or browser storage removes local data; exported files must be deleted separately.</p><p>No advertising or analytics SDK is enabled. The selected provider receives sign-in and encrypted backup traffic only when you connect. The website host may process routine requests and technical logs. The planner is for personal organization, not medical or financial advice.</p><p>Support and full privacy policy: <span class="muted">github.com/shreejitechventures/evolyra-life/issues</span> and <span class="muted">evolyra-life-app.annualbard1024.chatgpt.site/privacy.html</span>. Never include diary entries, passwords or backups in public reports.</p></div>');
      return true;
    case 'deleteLocalAccount':
      if(!diaryStorage.activeEmail()||welcomeBusy)return true;
      openBox('Delete local account','<form id="deleteDiaryForm" class="formgrid"><p>This permanently deletes the unlocked encrypted account and its diary on this device. Export a backup first. Guest data and other accounts remain unchanged; exported backups are not removed.</p><label>Type DELETE to confirm<input name="confirmation" required autocomplete="off"></label><div role="alert"></div><button class="btn" type="submit">Permanently delete account</button></form>');
      {const f=$('#deleteDiaryForm');f.onsubmit=async e=>{
        e.preventDefault();e.stopPropagation();if(welcomeBusy)return;
        if(f.elements.confirmation.value!=='DELETE'){f.querySelector('[role=alert]').textContent='Type DELETE exactly.';return}
        welcomeBusy=true;f.querySelector('button').disabled=true;
        try{diaryCloud.disconnect();await diaryStorage.deleteAccount();st=undefined;tx=[];formAction=null;redoHistory.clear();hide=false;zen=false;modal.close();modal.innerHTML='';await startWelcome();msg('Local account deleted')}
        catch(err){f.querySelector('[role=alert]').textContent=err.message;f.querySelector('button').disabled=false}
        finally{welcomeBusy=false}
      }}
      return true;
    case 'welcomeCover':
      if(welcomeBusy||!coverNames[i])return true;
      selectedCover=i;coverExplicit=true;welcomeRender();return true;
    case 'welcomeGuest':
      if(welcomeBusy||diaryStorage.activeEmail())return true;
      st=safeCopy(welcomeGuest||freshState());activatePlanner();return true;
    case 'welcomeSignIn':accountForm(false);return true;
    case 'welcomeCreate':accountForm(true);return true;
    case 'welcomeOpen':if(!welcomeBusy&&diaryStorage.activeEmail())activatePlanner();return true;
    case 'welcomeHome':showWelcome();return true;
    case 'welcomeBackup':case 'welcomeRestore':
      if(welcomeBusy)return true;
      if(!diaryStorage.activeEmail())st=safeCopy(welcomeGuest||freshState());
      if(coverExplicit&&st)applyCover(st);
      backupBox(k==='welcomeBackup'?'backup':'restore');return true;
    default:return false;
  }
}
startWelcome();
