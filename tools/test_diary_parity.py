"""Exercise the exact same static diary across browser/Android/Windows shells."""
from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
import functools, threading, tempfile, os, re, json
from playwright.sync_api import sync_playwright
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'diary-app/www'
APPROVED=ROOT/'design/approved-web-demo'
TABS=['Today','Week','Month','Year','Habits','Mood','Goals','Finance','Health','Meals','Grocery','Lists','Memories','Notes','Settings']
def serve(directory):
    class Handler(SimpleHTTPRequestHandler):
        def log_message(self,*args): pass
    server=ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Handler,directory=str(directory)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    return server, f'http://127.0.0.1:{server.server_port}/index.html'
def click(p, action):
    modal = p.locator(f'#modal[open] [data-a="{action}"]')
    if modal.count(): modal.first.click()
    else: p.locator(f'[data-a="{action}"]').first.click()
def submit(p):
    p.locator('#modal button[type=submit]').click()
    p.locator('#modal').wait_for(state='hidden')
def tab(p,name):
    click(p,'tab:'+name)
    assert p.locator('.tab[aria-current]').inner_text()==name
def guest(p):
    p.locator('[data-a="welcomeGuest"]').wait_for()
    click(p,'welcomeGuest')
    p.locator('.nav .tab').first.wait_for()
def show_welcome(p):
    tab(p,'Settings');click(p,'welcomeHome')
    p.locator('[data-a="welcomeGuest"]').wait_for()
def account(p,email,password,create=False,copy=False):
    click(p,'welcomeCreate' if create else 'welcomeSignIn')
    f=p.locator('#accountForm')
    f.locator('[name=email]').fill(email)
    f.locator('[name=password]').fill(password)
    if create:
        f.locator('[name=confirm]').fill(password)
        if copy:f.locator('[name=copy]').check()
    f.locator('[type=submit]').click()
    p.locator('[data-a="welcomeOpen"]').wait_for()
def snapshot(p):
    return p.evaluate('diaryStorage.pending().then(()=>diaryStorage.read())')
def shape(p):
    # Compare exact rendered planner content for sample mode to the approved demo.
    return p.locator('#book').evaluate('(el)=>el.innerHTML')
def render_checks(p,width):
    assert p.locator('.nav .tab').all_text_contents()==TABS
    if width<=700: assert p.locator('.nav').evaluate('el=>getComputedStyle(el).position')=='fixed'
    if width>=1100: assert p.locator('.pages').evaluate('el=>getComputedStyle(el).display')=='grid'
    assert p.evaluate('document.documentElement.scrollWidth <= innerWidth+2'), f'horizontal overflow at {width}'
def fill(p,name,val):
    p.locator('#modal [name="'+name+'"]').fill(val)
def run():
    old, oldurl=serve(APPROVED); new, url=serve(SOURCE)
    try:
        with sync_playwright() as pw:
            launch={'headless':True,'args':['--no-sandbox']}
            if os.environ.get('CHROMIUM_PATH'):launch['executable_path']=os.environ['CHROMIUM_PATH']
            browser=pw.chromium.launch(**launch)
            out=Path('diary-qa');out.mkdir(exist_ok=True)
            for width,height,label in [(390,844,'phone'),(800,1100,'tablet'),(1440,900,'pc')]:
                context=browser.new_context(viewport={'width':width,'height':height})
                ref=context.new_page();p=context.new_page();errors=[]
                p.on('pageerror',lambda e:errors.append(str(e)))
                ref.goto(oldurl);ref.locator('.nav .tab').first.wait_for()
                p.goto(url);p.locator('.welcomeCovers').wait_for()
                assert p.locator('.welcomeCover').count()==8
                assert p.evaluate('document.documentElement.scrollWidth <= innerWidth+2')
                p.screenshot(path=str(out/f'{label}-welcome.png'),full_page=True)
                click(p,'welcomeCover:4')
                guest(p)
                assert snapshot(p)['cover']==4 and snapshot(p)['theme']=='Lavender'
                assert len(snapshot(p)['tasks'])==0
                tab(p,'Settings');click(p,'reset');submit(p)
                # Sample mode must preserve page geometry and exact function markup,
                # except for privacy/backups wording and status labels.
                for name in TABS:
                    tab(ref,name);tab(p,name);render_checks(p,width)
                    if name not in ['Settings','Memories','Notes']:
                        assert shape(p)==shape(ref), (label,name,'demo parity mismatch')
                    p.screenshot(path=str(out/f'{label}-{name.lower()}.png'),full_page=False)
                assert not errors,(label,errors)
                context.close()
            # Functional tests, including same-source features and persistent data.
            context=browser.new_context(viewport={'width':390,'height':844},accept_downloads=True)
            p=context.new_page();errors=[];p.on('pageerror',lambda e:errors.append(str(e)))
            p.goto(url);guest(p)
            today=snapshot(p)['day']
            click(p,'priority');fill(p,'title','Test personal priority');submit(p)
            p.locator('[data-task]').first.check()
            p.locator('[data-note="intent'+today+'"]').fill('My private intention')
            assert snapshot(p)['tasks'][0]['done']
            tab(p,'Habits');click(p,'newHabit');fill(p,'title','Read');submit(p)
            click(p,'habit:0:'+today);assert 0 in snapshot(p)['logs'][today]
            tab(p,'Mood');click(p,'pickMood:'+today);click(p,'mood:3')
            assert snapshot(p)['moods'][today]==3
            tab(p,'Health');click(p,'sleep:0.5');click(p,'quality:2');click(p,'cycleDay:'+today)
            assert snapshot(p)['health'][today]['cycle']
            tab(p,'Meals');p.locator('[data-food="'+today+':0"]').fill('Breakfast test')
            tab(p,'Grocery');click(p,'shopAdd');fill(p,'items','Apples,Rice');submit(p);click(p,'toggleItem:0')
            assert len(snapshot(p)['shop'])==2
            tab(p,'Lists');click(p,'listAdd:5');fill(p,'name','Birthday test');submit(p)
            assert snapshot(p)['events'][0]['repeat']==5
            tab(p,'Finance');click(p,'entry');p.locator('#modal [name=type]').select_option('1');fill(p,'title','Salary test');fill(p,'amount','1000');submit(p)
            click(p,'goal');fill(p,'title','Savings test');fill(p,'target','500');submit(p)
            assert snapshot(p)['tx'][0]['amount']==1000
            tab(p,'Memories');click(p,'newMemory');p.locator('#memoryPhoto').set_input_files(str(SOURCE/'logo.png'))
            p.get_by_text('Photo ready',exact=True).wait_for();fill(p,'title','Memory test');fill(p,'story','Private story');submit(p)
            assert snapshot(p)['memories'][0]['photo'].startswith('data:image/jpeg')
            tab(p,'Notes');canvas=p.locator('#ink');canvas.scroll_into_view_if_needed();box=canvas.bounding_box()
            p.mouse.move(box['x']+20,box['y']+20);p.mouse.down();p.mouse.move(box['x']+70,box['y']+70,steps=5);p.mouse.up()
            assert len(snapshot(p)['sheets'][today][0]['lines'])==1
            click(p,'inkUndo');assert len(snapshot(p)['sheets'][today][0]['lines'])==0
            click(p,'inkRedo');assert len(snapshot(p)['sheets'][today][0]['lines'])==1
            click(p,'inkAdd');assert len(snapshot(p)['sheets'][today])==2
            tab(p,'Settings');click(p,'backup');p.locator('#backupForm [type=password]').fill('diary-test-password')
            with p.expect_download() as backup:
                p.locator('#backupForm button').click()
            with tempfile.TemporaryDirectory() as tmp:
                file=Path(tmp)/backup.value.suggested_filename;backup.value.save_as(file)
                assert file.suffix=='.evdiary'
                assert b'Private story' not in file.read_bytes()
                # Reject a wrong password without replacing any entries.
                click(p,'restore');p.locator('#backupForm [type=file]').set_input_files(str(file));p.locator('#backupForm [type=password]').fill('wrong-password-123')
                p.locator('#backupForm button').click()
                p.get_by_text('Check the password, file format and device storage.',exact=True).wait_for()
                assert len(snapshot(p)['memories'])==1
                click(p,'close')
                click(p,'fresh');submit(p)
                assert not snapshot(p)['memories']
                tab(p,'Settings');click(p,'restore');p.locator('#backupForm [type=file]').set_input_files(str(file));p.locator('#backupForm [type=password]').fill('diary-test-password');p.locator('#backupForm button').click();p.locator('#modal').wait_for(state='hidden')
                assert snapshot(p)['memories'][0]['story']=='Private story'
            # Offline startup: cached executable code, local photos and notes.
            p.evaluate('navigator.serviceWorker.ready');p.reload();guest(p)
            context.set_offline(True);p.reload();guest(p)
            tab(p,'Memories');assert p.get_by_text('Memory test',exact=True).count()==1
            assert snapshot(p)['tasks'][0]['title']=='Test personal priority'
            # New accounts can be created and unlocked entirely offline. Guest
            # storage and separate emails must not expose a private diary.
            show_welcome(p)
            account(p,'alice@example.test','alice-private-vault-123',create=True,copy=True)
            p.screenshot(path=str(out/'phone-account-unlocked.png'),full_page=True)
            click(p,'welcomeOpen');p.locator('.nav .tab').first.wait_for()
            tab(p,'Memories');assert p.get_by_text('Memory test',exact=True).count()==1
            tab(p,'Today');click(p,'task');fill(p,'title','Account-only private task');submit(p)
            assert any(x['title']=='Account-only private task' for x in snapshot(p)['tasks'])
            record=p.evaluate("""async()=>{const d=await new Promise((res,rej)=>{const r=indexedDB.open('evolyra-life-diary-v3',1);r.onsuccess=()=>res(r.result);r.onerror=()=>rej(r.error)});const rec=await new Promise(res=>{const r=d.transaction('planner').objectStore('planner').get('account:alice@example.test');r.onsuccess=()=>res(r.result)});d.close();return {keys:Object.keys(rec).sort(),ciphertext:new TextDecoder().decode(rec.data),salt:rec.salt.length,iv:rec.iv.length}}""")
            assert record['keys']==['data','iv','salt','version'] and record['salt']==16 and record['iv']==12
            assert 'Account-only private task' not in record['ciphertext']
            show_welcome(p)
            click(p,'welcomeSignIn');p.locator('#accountForm [name=email]').fill('alice@example.test');p.locator('#accountForm [name=password]').fill('incorrect-password-123')
            p.locator('#accountForm [type=submit]').click()
            p.get_by_text('Unable to unlock. Check the email and password on this device.',exact=True).wait_for()
            click(p,'close')
            guest(p);assert not any(x['title']=='Account-only private task' for x in snapshot(p)['tasks'])
            show_welcome(p)
            account(p,'bob@example.test','bob-private-vault-123',create=True)
            click(p,'welcomeOpen');p.locator('.nav .tab').first.wait_for()
            assert not snapshot(p)['tasks']
            show_welcome(p)
            p.reload();p.locator('[data-a="welcomeSignIn"]').wait_for()
            assert p.locator('.nav .tab').count()==0
            account(p,'alice@example.test','alice-private-vault-123')
            assert p.get_by_text('alice@example.test',exact=True).count()==1
            click(p,'welcomeBackup');p.locator('#backupForm [type=password]').fill('portable-backup-pass')
            with p.expect_download() as private_backup:
                p.locator('#backupForm button').click()
            with tempfile.TemporaryDirectory() as tmp:
                file=Path(tmp)/private_backup.value.suggested_filename;private_backup.value.save_as(file)
                assert b'Account-only private task' not in file.read_bytes()
                click(p,'welcomeHome');p.locator('[data-a="welcomeGuest"]').wait_for()
                click(p,'welcomeRestore');p.locator('#backupForm [type=file]').set_input_files(str(file));p.locator('#backupForm [type=password]').fill('portable-backup-pass')
                p.locator('#backupForm button').click();p.locator('#modal').wait_for(state='hidden')
                guest(p)
                assert any(x['title']=='Account-only private task' for x in snapshot(p)['tasks'])
            # A stale browser tab cannot overwrite newer diary data.
            context.set_offline(False)
            context.close()
            context=browser.new_context(viewport={'width':390,'height':844})
            p=context.new_page();q=context.new_page()
            p.goto(url);q.goto(url)
            p.locator('.welcomeCovers').wait_for();q.locator('.welcomeCovers').wait_for()
            p.evaluate("diaryStorage.write({...welcomeGuest,name:'Newer diary'})")
            conflict=q.evaluate("diaryStorage.write({...welcomeGuest,name:'Stale diary'}).then(()=>false,e=>e.message.includes('another window'))")
            assert conflict
            assert p.evaluate("diaryStorage.read().then(s=>s.name)")=='Newer diary'
            click(p,'productionInfo')
            assert p.get_by_text('Evolyra Life 1.1.0 · Free planner',exact=True).count()==1
            click(p,'close')
            account(p,'delete@example.test','delete-private-vault-123',create=True)
            click(p,'deleteLocalAccount')
            p.locator('#deleteDiaryForm [name=confirmation]').fill('DELETE')
            p.locator('#deleteDiaryForm button').click()
            p.locator('[data-a="welcomeGuest"]').wait_for()
            click(p,'welcomeSignIn')
            p.locator('#accountForm [name=email]').fill('delete@example.test')
            p.locator('#accountForm [name=password]').fill('delete-private-vault-123')
            p.locator('#accountForm button').click()
            p.get_by_text('Unable to unlock. Check the email and password on this device.',exact=True).wait_for()
            click(p,'close')
            assert p.evaluate("diaryStorage.guestRead().then(s=>s.name)")=='Newer diary'
            q.goto(url.replace('index.html','privacy.html'))
            assert q.get_by_role('heading',name='Privacy policy',exact=True).count()==1
            assert not errors,errors
            context.close();browser.close()
        print('PASS: 45 diary section checks, 3 welcome layouts, cover selection, local encrypted account isolation, wrong-password rejection, opening-screen backup/restore, offline restart.')
    finally:
        old.shutdown();new.shutdown()
if __name__=='__main__':run()
