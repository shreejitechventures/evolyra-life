// Dedicated explicit authorization page. Never reads diary records or stores a token.
(()=>{
  const params=new URLSearchParams(location.hash.slice(1)),state=params.get('state'),client=params.get('client');
  history.replaceState(null,'',location.pathname);
  const btn=document.getElementById('connect'),status=document.getElementById('status');
  const scope='openid https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/drive.appdata';
  const valid=/^[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$/.test(client||'')&&/^[a-f0-9]{64}$/.test(state||'')&&!!window.opener;
  if(!valid){status.textContent='Return to Evolyra Life and start sign-in again.';return}
  const timer=setInterval(()=>{
    if(!globalThis.google?.accounts?.oauth2)return;
    clearInterval(timer);
    btn.disabled=false;status.textContent='Your Google password is entered only on Google’s page.';
    btn.onclick=()=>{
      btn.disabled=true;status.textContent='Complete the Google consent prompt.';
      try{
        const tc=google.accounts.oauth2.initTokenClient({client_id:client,scope,include_granted_scopes:false,
          callback:r=>{
            if(r.error||!r.access_token||!google.accounts.oauth2.hasGrantedAllScopes(r,'https://www.googleapis.com/auth/drive.appdata','https://www.googleapis.com/auth/userinfo.email')){
              status.textContent='Google authorization was declined or required permissions were not granted.';btn.disabled=false;return;
            }
            window.opener?.postMessage({type:'evolyraGoogleOAuth',state,token:{access_token:r.access_token,expires_in:r.expires_in,scope:r.scope}},location.origin);
            status.textContent='Google authorized. Return to your diary.';window.close();
          },error_callback:()=>{status.textContent='Sign-in was cancelled or blocked. Try again.';btn.disabled=false}});
        tc.requestAccessToken({prompt:'select_account consent'});
      }catch{status.textContent='Unable to open Google sign-in. Try again.';btn.disabled=false}
    };
  },200);
  setTimeout(()=>{if(btn.disabled&&!globalThis.google?.accounts?.oauth2){clearInterval(timer);status.textContent='Google sign-in could not load. Check your network.'}},15000);
})();
