# Optional browser tests (Python + Playwright):  pip install playwright && playwright install chromium && python tests/e2e_browser.py
import os, shutil, tempfile, threading, http.server, functools, json
from playwright.sync_api import sync_playwright
site=tempfile.mkdtemp(); shutil.copy(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'),site+'/index.html'); open(site+'/config.js','w').write("window.X3_DB={url:'https://mock.supabase.co',key:'anon-key'};")
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(H,directory=site)); threading.Thread(target=srv.serve_forever,daemon=True).start()
BASE='http://127.0.0.1:%d/index.html'%srv.server_address[1]; R=[]; calls=[]
def ok(c,n): R.append(('PASS ' if c else 'FAIL ')+n)
def stub(route,req):
    h={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*','Content-Type':'application/json'}
    if req.method=='OPTIONS': return route.fulfill(status=204,headers=h)
    u=req.url; calls.append(u)
    if '/auth/v1/token?grant_type=password' in u:
        b=json.loads(req.post_data)
        if b['email']=='new@x.com': return route.fulfill(status=400,headers=h,body=json.dumps({'error_description':'Email not confirmed'}))
        return route.fulfill(status=200,headers=h,body=json.dumps({'access_token':'AT','refresh_token':'RT','expires_in':3600,'user':{'id':'u1','email':b['email']}}))
    if '/auth/v1/signup' in u: return route.fulfill(status=200,headers=h,body=json.dumps({'id':'u2','email':'new@x.com'}))
    if '/auth/v1/resend' in u: return route.fulfill(status=200,headers=h,body='{}')
    route.fulfill(status=200,headers=h,body='null' if '/rpc/' in u else '[]')
with sync_playwright() as p:
    b=p.chromium.launch(**({'executable_path':os.environ['CHROME']} if os.environ.get('CHROME') else {}))
    def ctx(w=390):
        c=b.new_context(viewport={'width':w,'height':800}); c.route('https://mock.supabase.co/**',stub); c.route('https://cdnjs.cloudflare.com/**',lambda r,q:r.fulfill(status=200,body='')); return c
    c=ctx(); pg=c.new_page(); errs=[]; pg.on('pageerror',lambda e: errs.append(str(e)))
    pg.goto(BASE); pg.wait_for_timeout(1200)
    ok(pg.locator('h1').count()==1 and pg.evaluate("getComputedStyle(document.querySelector('h1')).marginTop")=='0px','one h1, styled like before')
    ok(pg.locator('#keepIn').count()==1,'sign-in form has Keep me signed in')
    # invalid email
    pg.fill('#ce','not-an-email'); pg.fill('#cp','secret1'); pg.click('.card button:has-text("Sign in")'); pg.wait_for_timeout(300)
    ok('valid email' in pg.inner_text('#dlg'),'invalid email rejected before any request'); pg.click('#dlg .btn.pri')
    # unconfirmed email -> resend
    pg.fill('#ce','new@x.com'); pg.fill('#cp','secret1'); pg.click('.card button:has-text("Sign in")'); pg.wait_for_timeout(700)
    ok('confirm your email' in pg.inner_text('#dlg') and any('/auth/v1/resend' in x for x in calls),'unconfirmed email: friendly message + link re-sent'); pg.click('#dlg .btn.pri')
    # sign up passes redirect_to
    pg.evaluate("SB=supaDB({url:'https://mock.supabase.co',key:'anon-key'}); SB.signUp('new@x.com','secret1')"); pg.wait_for_timeout(300)
    ok(any('/auth/v1/signup?redirect_to=' in x for x in calls),'sign-up sends the confirmation link back to the site')
    # keep signed in OFF -> token not in localStorage
    pg.uncheck('#keepIn'); pg.fill('#ce','m@x.com'); pg.fill('#cp','secret1'); pg.click('.card button:has-text("Sign in")'); pg.wait_for_timeout(900)
    ls=pg.evaluate("localStorage.getItem('pm_supa')||''"); ss=pg.evaluate("sessionStorage.getItem('pm_sess')||''")
    ok('AT' not in ls and 'AT' in ss,'keep-signed-in OFF: token only in sessionStorage')
    pg.reload(); pg.wait_for_timeout(1000); ok(pg.evaluate("!!(SB && SB.signedIn())"),'still signed in after reload in same tab')
    c.close()
    c=ctx(); pg=c.new_page(); pg.goto(BASE); pg.wait_for_timeout(900)
    pg.fill('#ce','m@x.com'); pg.fill('#cp','secret1'); pg.click('.card button:has-text("Sign in")'); pg.wait_for_timeout(900)
    ok('AT' in pg.evaluate("localStorage.getItem('pm_supa')||''"),'keep-signed-in ON (default): stays signed in as before')
    pg.evaluate("SB.signOut()"); pg.wait_for_timeout(200)
    ok('AT' not in pg.evaluate("(localStorage.getItem('pm_supa')||'')+(sessionStorage.getItem('pm_sess')||'')"),'sign out removes the token everywhere')
    c.close()
    # error screen hides stack; titles; noindex; tabs
    c=ctx(); pg=c.new_page(); errs=[]; pg.on('pageerror',lambda e: errs.append(str(e))); pg.goto(BASE); pg.wait_for_timeout(1000)
    r=pg.evaluate("""()=>{ BUILD='artifact'; kioskOff(); leaveStart(); VIEWS.__x=function(){ throw new Error('boom SECRETSTACK'); }; UI.tab='__x'; render(); var h=document.getElementById('main').innerHTML; UI.tab='board'; render();
      var bad=[]; ['en','ar'].forEach(function(l){ UI.lang=l; TABS.forEach(function(t){ UI.tab=t[0]; render(); if(/<h3>Error|<h3>خطأ/.test(document.getElementById('main').innerHTML)) bad.push(l+t[0]); }); }); UI.lang='en'; UI.tab='board'; render();
      return {stack:/SECRETSTACK/.test(h), friendly:/reload/i.test(h), bad:bad, title:document.title, robots:document.querySelector('meta[name=robots]').content}; }""")
    ok(not r['stack'] and r['friendly'],'production error screen hides the stack trace')
    ok(not r['bad'],'all tabs render EN/AR %s'%r['bad']); ok(r['title'].startswith('Board · X3') and r['robots']=='index,follow','per-tab title: %s'%r['title'])
    pg.goto(BASE+'?debug=1'); pg.wait_for_timeout(800)
    ok(pg.evaluate("(function(){ BUILD='artifact'; kioskOff(); leaveStart(); VIEWS.__x=function(){ throw new Error('SECRETSTACK'); }; UI.tab='__x'; render(); return /SECRETSTACK/.test(document.getElementById('main').innerHTML); })()"),'?debug=1 still shows details for you')
    pg2=c.new_page(); pg2.goto(BASE+'#l=abc123'); pg2.wait_for_timeout(1200)
    ok(pg2.evaluate("document.querySelector('meta[name=robots]').content")=='noindex,nofollow' and 'Live' in pg2.title(),'live link is noindex with its own title')
    pg2.goto('about:blank'); pg2.goto(BASE+'#club=AB12CD34'); pg2.wait_for_timeout(1200)
    ok(pg2.evaluate("document.querySelector('meta[name=robots]').content")=='index,follow','club page stays indexable')
    imgs=pg2.evaluate("[...document.querySelectorAll('img')].filter(i=>!i.hasAttribute('alt')||(!i.alt&&i.offsetParent)).length"); ok(imgs==0,'every visible image has alt text')
    ok(not errs,'no page errors %s'%errs[:2]); c.close()
    # file upload validation in the real picker
    c=ctx(); pg=c.new_page(); pg.goto(BASE); pg.wait_for_timeout(900)
    tmp=tempfile.mkdtemp(); open(tmp+'/x.svg','w').write('<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>')
    pg.evaluate("BUILD='artifact';kioskOff();leaveStart()")
    with pg.expect_file_chooser() as fc: pg.evaluate("pickPhoto(function(){ window.__got=1; })")
    fc.value.set_files(tmp+'/x.svg'); pg.wait_for_timeout(500)
    ok(not pg.evaluate("window.__got") and 'photo' in pg.inner_text('#dlg').lower(),'SVG upload rejected')
    c.close()
    # CLS + mobile
    c=ctx(320); pg=c.new_page(); pg.goto(BASE); pg.wait_for_timeout(1500)
    cls=pg.evaluate("new Promise(r=>{let v=0;new PerformanceObserver(l=>{for(const e of l.getEntries()) if(!e.hadRecentInput) v+=e.value;}).observe({type:'layout-shift',buffered:true});setTimeout(()=>r(v),500);})")
    ok(cls<0.1,'layout shift (CLS) on load: %.3f'%cls)
    ok(pg.evaluate("document.documentElement.scrollWidth<=document.documentElement.clientWidth+1"),'no sideways scroll at 320px')
    b.close()
srv.shutdown(); print('\n'.join(R)); print(sum(r.startswith('PASS') for r in R),'/',len(R))
