"""Deterministic provider-contract test: no actual Microsoft account or secrets."""
from test_diary_parity import serve, SOURCE, click, guest, account, snapshot, tab, submit, fill
from playwright.sync_api import sync_playwright
from urllib.parse import urlparse, parse_qs, urlencode
import hashlib, base64, json, os
def run():
    server,url=serve(SOURCE)
    origin=url.rsplit('/',1)[0]
    files={}; auth={}; token_calls=[]; remote_requests=[]
    client="12345678-1234-1234-1234-123456789abc"
    def route(r):
        request=r.request; u=urlparse(request.url); path=u.path
        headers={'Access-Control-Allow-Origin':origin,'Access-Control-Allow-Methods':'GET, POST, PUT, OPTIONS','Access-Control-Allow-Headers':'Authorization, Content-Type, If-None-Match'}
        def send(obj,status=200):r.fulfill(status=status,content_type='application/json',headers=headers,body=json.dumps(obj))
        if u.hostname=='127.0.0.1' and path.endswith('/cloud-config.js'):
            return r.fulfill(content_type='text/javascript',body=f'const EVOLYRA_CLOUD_CONFIG=Object.freeze({{microsoftClientId:"{client}"}});')
        if u.hostname=='127.0.0.1':return r.continue_()
        remote_requests.append((request.method,path))
        if request.method=='OPTIONS':return r.fulfill(status=204,headers=headers,body='')
        if u.hostname=='login.microsoftonline.com' and path.endswith('/authorize'):
            q=parse_qs(u.query);assert q['client_id']==[client] and q['code_challenge_method']==['S256']
            assert 'Files.ReadWrite.AppFolder' in q['scope'][0] and 'Files.ReadWrite.All' not in q['scope'][0]
            code='fake-auth-'+str(len(auth));auth[code]=q['code_challenge'][0]
            return r.fulfill(status=302,headers={'Location':q['redirect_uri'][0]+'?'+urlencode({'state':q['state'][0],'code':code})},body='')
        if u.hostname=='login.microsoftonline.com' and path.endswith('/token'):
            q=parse_qs(request.post_data);assert q['client_id']==[client] and 'client_secret' not in q
            challenge=base64.urlsafe_b64encode(hashlib.sha256(q['code_verifier'][0].encode()).digest()).decode().rstrip('=')
            assert auth.pop(q['code'][0])==challenge
            token_calls.append(1)
            return send({'access_token':'mock-access','refresh_token':'mock-refresh','expires_in':3600})
        if u.hostname=='graph.microsoft.com':
            assert request.headers.get('authorization')=='Bearer mock-access'
            if path=='/v1.0/me':return send({'id':'verified-ms-user-123','mail':'sync@example.test'})
            if path=='/v1.0/me/drive/special/approot':return send({'id':'app-folder'})
            if path=='/v1.0/me/drive/items/app-folder/children':return send({'value':[v[0] for v in files.values()]})
            if path.startswith('/v1.0/me/drive/items/app-folder:/') and path.endswith(':/content'):
                name=path.split(':/')[1];assert name.startswith('evsync-v1-') and name.endswith('.json')
                body=request.post_data
                assert 'Cloud private task' not in body and 'Second device private task' not in body and 'sync@example.test' not in body
                assert set(json.loads(body).keys())=={'format','salt','iv','data'}
                assert name not in files
                info={'id':str(len(files)+1),'name':name,'size':len(body),'lastModifiedDateTime':'2026-12-28T01:00:00Z'}
                files[name]=(info,body);return send(info,201)
            if path.startswith('/v1.0/me/drive/items/'):
                id=path.split('/')[-1]
                info=next(v[0] for v in files.values() if v[0]['id']==id)
                return send({**info,'@microsoft.graph.downloadUrl':'https://onedrive.live.com/mock/'+id})
        if u.hostname=='onedrive.live.com':
            assert 'authorization' not in request.headers
            id=path.split('/')[-1];body=next(v[1] for v in files.values() if v[0]['id']==id)
            return r.fulfill(status=200,headers=headers,content_type='application/json',body=body)
        raise AssertionError('Unexpected provider request '+request.method+' '+request.url)
    try:
        with sync_playwright() as pw:
            launch={'headless':True,'args':['--no-sandbox']}
            if os.environ.get('CHROMIUM_PATH'):launch['executable_path']=os.environ['CHROMIUM_PATH']
            browser=pw.chromium.launch(**launch)
            def device():
                ctx=browser.new_context(service_workers='block',viewport={'width':800,'height':1000})
                ctx.route('**/*',route)
                p=ctx.new_page();p.on('dialog',lambda d:d.accept());p.goto(url);p.locator('.welcomeCovers').wait_for()
                assert not p.locator('#cloudPanelBody').count()
                return ctx,p
            def setup(p):
                click(p,'cloudPanel');click(p,'cloudConnect')
                p.get_by_text('Microsoft account verified:',exact=False).wait_for(timeout=20000)
                click(p,'cloudLocalCreate')
                f=p.locator('#accountForm');assert f.locator('[name=email]').input_value()=='sync@example.test'
                f.locator('[name=password]').fill('private-local-password-123');f.locator('[name=confirm]').fill('private-local-password-123')
                f.locator('[type=submit]').click()
                p.locator('#cloudConnectForm').wait_for(timeout=20000)
                f=p.locator('#cloudConnectForm');f.locator('[name=passphrase]').fill('encrypted-cloud-password-123');f.locator('[name=confirmation]').fill('encrypted-cloud-password-123');f.locator('button').click()
                # Explicit first-device upload or initial restore on new device.
                p.locator('[data-a=cloudKeep]').wait_for(timeout=20000)
            c,p=device();assert not remote_requests
            setup(p);click(p,'cloudKeep')
            p.locator('#cloudStatus').filter(has_text='Encrypted cloud copy saved').wait_for(timeout=20000)
            click(p,'close');click(p,'welcomeOpen');p.locator('.nav .tab').first.wait_for()
            tab(p,'Today');click(p,'task');fill(p,'title','Cloud private task');submit(p)
            tab(p,'Settings');click(p,'cloudPanel');click(p,'cloudSyncNow')
            p.locator('#cloudStatus').filter(has_text='Encrypted cloud copy saved').wait_for(timeout=20000);assert len(files)==2
            click(p,'close')
            c2,q=device();setup(q)
            q.locator('[data-a^="cloudUse:"]').first.click()
            q.locator('#cloudStatus').filter(has_text='Cloud version opened').wait_for(timeout=20000)
            click(q,'close');click(q,'welcomeOpen');q.locator('.nav .tab').first.wait_for()
            assert any(t['title']=='Cloud private task' for t in snapshot(q)['tasks'])
            # Local edits on device 2, then device 1 automatically resolves the new head if unchanged.
            tab(q,'Today');click(q,'task');fill(q,'title','Second device private task');submit(q);tab(q,'Settings');click(q,'cloudPanel');click(q,'cloudSyncNow')
            q.locator('#cloudStatus').filter(has_text='Encrypted cloud copy saved').wait_for(timeout=20000)
            click(q,'close')
            click(p,'cloudPanel');click(p,'cloudSyncNow')
            p.locator('#cloudStatus').filter(has_text='Updated from your cloud').wait_for(timeout=20000);click(p,'close')
            assert any(t['title']=='Second device private task' for t in snapshot(p)['tasks'])
            assert len(token_calls)==2
            c.close();c2.close();browser.close()
        print('PASS: mocked Microsoft PKCE login, verified matching local identity, encrypted uploads, second-device restore and sync, no plaintext or unauthorized cloud requests.')
    finally:server.shutdown()
if __name__=='__main__':run()
