"""Check cold start, offline reload and isolation in the built web artifact."""
from functools import partial
from http.server import ThreadingHTTPServer,SimpleHTTPRequestHandler
from threading import Thread
from pathlib import Path
import shutil
from playwright.sync_api import sync_playwright

class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self,*args): pass

server=ThreadingHTTPServer(('127.0.0.1',0),partial(QuietHandler,directory='app/build'))
Thread(target=server.serve_forever,daemon=True).start()
try:
    with sync_playwright() as p:
        browser=p.chromium.launch(executable_path=shutil.which('google-chrome'),args=['--enable-unsafe-swiftshader'])
        context=browser.new_context(viewport={'width':390,'height':844})
        page=context.new_page()
        errors=[]
        external=[]
        origin=f'http://127.0.0.1:{server.server_port}/'
        page.on('pageerror',lambda error: errors.append(str(error)))
        def intercept(route):
            url=route.request.url
            if url.startswith(('https://','http://')) and not url.startswith(origin):
                external.append(url.split('/')[2])
                route.abort()
            else:
                route.continue_()
        page.route('**/*',intercept)
        page.goto(origin+'web/')
        page.wait_for_function("!!navigator.serviceWorker.controller",timeout=60000)
        page.wait_for_selector('flutter-view',state='attached',timeout=45000)
        page.wait_for_timeout(3000)
        page.screenshot(path='web-mobile.png')
        context.set_offline(True)
        page.set_viewport_size({'width':1280,'height':850})
        page.reload()
        page.wait_for_selector('flutter-view',state='attached',timeout=45000)
        page.wait_for_timeout(3000)
        page.screenshot(path='web-offline.png')
        print('Off-origin requests blocked:',external)
        assert not errors,errors
        assert Path('web-offline.png').stat().st_size>14000,'Expected a rendered dashboard'
        assert not external,external
        print('Dashboard started offline from the local cache.')
        browser.close()
finally:
    server.shutdown()
