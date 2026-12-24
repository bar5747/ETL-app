from playwright.sync_api import sync_playwright as P
import json,urllib.request
API='http://127.0.0.1:9301'
def sql(q): return json.load(urllib.request.urlopen(urllib.request.Request(API+'/sql',json.dumps({'sql':q}).encode())))
bad=0
def ok(n,c):
    global bad
    print('ok  ' if c else 'FAIL',n)
    if not c: bad+=1
with P() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome');errs=[]
    def user():
        c=b.new_context(viewport={'width':390,'height':844});g=c.new_page()
        g.on('pageerror',lambda e:errs.append(str(e)));g.on('console',lambda m:errs.append(m.text) if m.type=='error' and 'Content Security' in m.text else None)
        def h(r):
            q=r.request;u=q.url.split('.supabase.co',1)[1];x=r.fetch(url=API+u);r.fulfill(response=x)
        c.route('**://*.supabase.co/**',h);g.goto('http://127.0.0.1:9300/');g.wait_for_selector('form');return g
    N=[0]
    def shot(g): g.wait_for_timeout(600);w=g.evaluate('document.documentElement.scrollWidth');ok(f'width {N[0]}',w<=390);g.screenshot(path=f'/home/claude/a{N[0]}.png');N[0]+=1
    def toast(g): g.wait_for_timeout(350);return g.inner_text('#toast')
    m=user();shot(m)
    def signup(g,n,e):
        g.click('[data-x=up]');g.fill('#uN',n);g.fill('#uE',e);g.fill('#uP','test-pass-123');g.click('form .btn')
    signup(m,'בר','a@x.co');m.wait_for_selector('nav .plus');ok('first user is manager',True);m.click('nav [data-x=stock]');m.click('main [data-a=add]')
    for n,q in(('פנס PAR 18×10W','40'),('ראש נע <b>x</b>','12')): m.fill('#mN',n);m.fill('#mQ',q);m.click('#addF .btn');m.wait_for_function('n=>document.querySelector("#app").innerText.includes("נוספו עכשיו")&&document.querySelector("#mN").value===""',arg=n)
    shot(m);ok('saved in db',sql("select count(*)::int c,sum(total)::int t from models")[0]=={'c':2,'t':52});ok('html escaped',m.locator('main b b').count()==0)
    m.click('nav [data-x=stock]');shot(m);m.fill('#q','PAR');ok('search',m.locator('#sl li').count()==1);m.click('#sl button');shot(m)
    m.fill('#mQ','44');m.click('#editF .btn');m.wait_for_timeout(500);ok('edit',sql("select total t from models where name like '%PAR%'")[0]['t']==44)
    w=user();signup(w,'יוסי','b@x.co');w.wait_for_selector('[data-a=again]');shot(w);ok('worker blocked',w.locator('#sl').count()==0)
    m.click('nav [data-x=more]');m.click('main [data-x=team]');m.wait_for_selector('[data-a=act]');shot(m);m.click('[data-a=act]');m.wait_for_selector('[data-a=setrole]')
    w.click('[data-a=again]');w.click('nav [data-x=stock]');w.wait_for_selector('#sl li button');ok('worker sees stock, cannot add',not w.is_visible('.plus'));w.click('#sl li button');ok('worker cannot edit',w.locator('#editF').count()==0)
    m.click('[data-r=lead]');m.wait_for_timeout(500);ok('role',sql("select role from profiles where full_name='יוסי'")[0]['role']=='lead')
    w.reload();w.wait_for_selector('.hero');ok('session survives reload',True)
    # ציוד בשימוש: אי אפשר להסיר או לרדת מתחתיו
    sql("insert into repairs(model_id,qty) select id,3 from models where name like '%PAR%'")
    m.click('nav [data-x=stock]');m.wait_for_timeout(500);m.fill('#q','PAR');m.click('#sl button');m.fill('#mQ','2');m.click('#editF .btn');ok('below in use: '+toast(m),'אי אפשר' in m.inner_text('#toast'));m.click('[data-a=del]');ok('delete in use',sql("select count(*)::int c from models where archived")[0]['c']==0)
    m.click('nav [data-x=stock]');m.fill('#q','ראש');m.click('#sl button');m.click('[data-a=del]');m.click('[data-a=del]');m.wait_for_timeout(500);ok('archive',sql("select count(*)::int c from models where archived")[0]['c']==1)
    m.click('nav [data-x=more]');m.click('main [data-x=team]');m.click('[data-a=out]');m.wait_for_selector('#inF');m.fill('#uE','a@x.co');m.fill('#uP','wrong');m.click('#inF .btn');ok('wrong password: '+toast(m),'לא נכונים' in m.inner_text('#toast'))
    m.fill('#uP','test-pass-123');m.click('#inF .btn');m.wait_for_selector('.hero');ok('login again',True)
    m.context.unroute('**://*.supabase.co/**');m.context.route('**://*.supabase.co/**',lambda r:r.abort());m.click('nav [data-x=stock]');m.wait_for_timeout(400);m.click('main [data-a=add]');m.fill('#mN','x');m.click('#addF .btn');m.wait_for_timeout(6000);t=m.inner_text('#toast');ok('offline: '+t+' | field kept: '+m.input_value('#mN'),'חיבור' in t and m.input_value('#mN')=='x')
    import re
    v=json.load(open('../public/version.json'))['v'];ok('version numbers match',int(re.search(r'VER=(\d+)',open('../public/app.js').read()).group(1))==v)
    c=b.new_context(viewport={'width':390,'height':844});g=c.new_page();g.goto('http://127.0.0.1:9300/');g.wait_for_selector('#inF');g.wait_for_timeout(400);ok('no banner when current',not g.is_visible('#upd'))
    c.route('**/version.json',lambda r:r.fulfill(json={'v':v+1}));g.reload();g.wait_for_selector('#upd:visible');ok('banner on new version',True)
    print('errors',errs);ok('no page errors',not errs)
print('FAILED' if bad else 'ALL PASSED',bad)
