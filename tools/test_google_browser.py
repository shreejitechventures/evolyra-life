"""Google provider contract: explicitly mocked GIS and Drive, no live account."""
from test_diary_parity import serve,SOURCE,click,snapshot,tab,submit,fill
from playwright.sync_api import sync_playwright
from urllib.parse import urlparse,parse_qs
import json,os
def run():
    server,url=serve(SOURCE);origin=url.rsplit('/',1)[0]
    files={};pending={};requests=[];unverified=False
    client="mock-google-web.apps.googleusercontent.com"
    scopes="openid https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/drive.appdata"
    def route(r):
        req=r.request;u=urlparse(req.url);path=u.path;q=parse_qs(u.query)
        h={'Access-Control-Allow-Origin':origin,'Access-Control-Allow-Methods':'GET, POST, PUT, OPTIONS','Access-Control-Allow-Headers':'Authorization, Content-Type, X-Upload-Content-Type, X-Upload-Content-Length, Content-Range','Access-Control-Expose-Headers':'Location'}
        def send(obj,status=200,extra={}):r.fulfill(status=status,content_type='application/json',headers={**h,**extra},body=json.dumps(obj))
        if u.hostname=='127.0.0.1':
            if path.endswith('/cloud-config.js'):return r.fulfill(content_type='text/javascript',body=f'const EVOLYRA_CLOUD_CONFIG=Object.freeze({{microsoftClientId:"",googleWebClientId:"{client}"}});')
            return r.continue_()
        requests.append((req.method,u.hostname,path))
        if u.hostname=='accounts.google.com' and path=='/gsi/client':
            script="""window.google={accounts:{oauth2:{
             initTokenClient(config){if(config.client_id!==%s||!config.scope.includes('drive.appdata')||config.scope.includes('drive.readonly'))throw Error('Unexpected scope');return {requestAccessToken(){setTimeout(()=>config.callback({access_token:'mock-google-token',expires_in:3600,scope:%s}),10)}}},
             hasGrantedAllScopes(response,...required){return required.every(s=>response.scope.split(' ').includes(s));}
            }}};"""%(json.dumps(client),json.dumps(scopes))
            return r.fulfill(content_type='text/javascript',body=script)
        if req.method=='OPTIONS':return r.fulfill(status=204,headers=h,body='')
        assert req.headers.get('authorization')=='Bearer mock-google-token',req.url
        if u.hostname=='openidconnect.googleapis.com' and path=='/v1/userinfo':
            return send({'sub':'mock-google-account','email':'google@example.test','email_verified':not unverified})
        if u.hostname=='www.googleapis.com':
            if req.method=='GET' and path=='/drive/v3/files':
                assert q['spaces']==['appDataFolder'];return send({'files':[v[0] for v in files.values()]})
            if req.method=='GET' and path.startswith('/drive/v3/files/'):
                assert q['alt']==['media'];i=path.split('/')[-1];return r.fulfill(status=200,content_type='application/json',headers=h,body=files[i][1])
            if req.method=='POST' and path=='/upload/drive/v3/files':
                meta=json.loads(req.post_data);assert meta['parents']==['appDataFolder'] and meta['name'].startswith('evsync-v1-')
                assert q['uploadType']==['resumable']
                i=str(len(pending)+len(files)+1);pending[i]=(meta,int(req.headers['x-upload-content-length']))
                return r.fulfill(status=200,headers={**h,'Location':'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&upload_id='+i},body='')
            if req.method=='PUT' and path=='/upload/drive/v3/files':
                i=q['upload_id'][0];meta,size=pending.pop(i);raw=req.post_data
                assert len(raw.encode())==size and req.headers['content-range']==f'bytes 0-{size-1}/{size}'
                assert 'Google private task' not in raw and 'google@example.test' not in raw
                assert set(json.loads(raw))=={'format','salt','iv','data'}
                assert not any(v[0]['name']==meta['name'] for v in files.values())
                info={'id':i,'name':meta['name'],'modifiedTime':'2026-12-28T06:00:00Z','size':str(size)}
                files[i]=(info,raw);return send(info,201)
        raise AssertionError('Unexpected provider request '+req.method+' '+req.url)
    try:
        with sync_playwright() as pw:
            opts={'headless':True,'args':['--no-sandbox']}
            if os.environ.get('CHROMIUM_PATH'):opts['executable_path']=os.environ['CHROMIUM_PATH']
            browser=pw.chromium.launch(**opts)
            def device():
                ctx=browser.new_context(service_workers='block',viewport={'width':800,'height':1000})
                ctx.route('**/*',route);p=ctx.new_page();p.on('dialog',lambda d:d.accept())
                p.goto(url);p.locator('.welcomeCovers').wait_for()
                return ctx,p
            def auth(p,expect_success=True):
                click(p,'cloudPanel')
                with p.expect_popup() as popup:click(p,'cloudConnectGoogle')
                g=popup.value;g.locator('#connect').click(timeout=20000)
                if not expect_success:
                    p.locator('#cloudStatus').filter(has_text='verified account email').wait_for(timeout=20000);return
                p.get_by_text('Google account verified:',exact=False).wait_for(timeout=20000)
                click(p,'cloudLocalCreate')
                f=p.locator('#accountForm');assert f.locator('[name=email]').input_value()=='google@example.test'
                f.locator('[name=password]').fill('google-local-password-123');f.locator('[name=confirm]').fill('google-local-password-123');f.locator('[type=submit]').click()
                f=p.locator('#cloudConnectForm');f.locator('[name=passphrase]').fill('google-cloud-passphrase-123');f.locator('[name=confirmation]').fill('google-cloud-passphrase-123');f.locator('button').click()
                p.locator('[data-a=cloudKeep]').wait_for(timeout=20000)
            c,p=device();assert requests==[]
            auth(p);click(p,'cloudKeep');p.locator('#cloudStatus').filter(has_text='Encrypted cloud copy saved').wait_for(timeout=20000)
            click(p,'close');click(p,'welcomeOpen');p.locator('.nav .tab').first.wait_for()
            tab(p,'Today');click(p,'task');fill(p,'title','Google private task');submit(p)
            tab(p,'Settings');click(p,'cloudPanel');click(p,'cloudSyncNow')
            p.locator('#cloudStatus').filter(has_text='Encrypted cloud copy saved').wait_for(timeout=20000)
            assert len(files)==2
            click(p,'close')
            c2,q=device();auth(q);q.locator('[data-a^="cloudUse:"]').first.click()
            q.locator('#cloudStatus').filter(has_text='Cloud version opened').wait_for(timeout=20000)
            click(q,'close');click(q,'welcomeOpen');q.locator('.nav .tab').first.wait_for()
            assert any(t['title']=='Google private task' for t in snapshot(q)['tasks'])
            unverified=True
            c3,wrong=device();auth(wrong,False)
            assert not wrong.locator('[data-a=cloudLocalCreate]').count()
            c.close();c2.close();c3.close();browser.close()
        print('PASS: explicit Google GIS popup, verified email rejection, appDataFolder-only access, encrypted resumable upload, new-device restore.')
    finally:server.shutdown()
if __name__=='__main__':run()
