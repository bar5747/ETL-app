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
    def shot(g): g.wait_for_timeout(600);w=g.evaluate('document.documentElement.scrollWidth');ok(f'width {N[0]}',w<=390);g.screenshot(path=f'/home/claude/p{N[0]}.png');N[0]+=1
    def toast(g): g.wait_for_timeout(350);return g.inner_text('#toast')
    def signup(g,n,e):
        g.click('[data-x=up]');g.fill('#uN',n);g.fill('#uE',e);g.fill('#uP','test-pass-123');g.click('form .btn')
    def btn(g,a,t=''): g.click(f'main [data-a={a}]');g.wait_for_timeout(500)
    st=lambda n:sql(f"select status s from events where name='{n}'")[0]['s']
    sql("insert into models(name,category,total,track,location,watts) values('פנס PAR 18×10W','תאורה',40,'qty','מדף א1',180),('רמקול','הגברה',8,'unit','רצפה ג1',500),('גאפה','מתכלה',30,'use','ארון ו1',0)") if False else None
    m=user();signup(m,'בר','a@x.co');m.wait_for_selector('nav .plus')
    for n,c,q,t in(('פנס PAR 18×10W','תאורה',40,'qty'),('ראש נע ספוט','תאורה',8,'unit'),('רמקול 12','הגברה',8,'unit')):
        m.click('nav [data-x=stock]');m.click('main [data-a=add]');m.fill('#mN',n);m.select_option('#mC',c);m.fill('#mQ',str(q));m.select_option('#mT',t);m.click('#addF .btn');m.wait_for_timeout(400)
    m.click('nav .plus');m.click('main [data-a=newE]');m.wait_for_selector('#eN');m.fill('#eN','הופעה');m.wait_for_timeout(500)
    for t,n in(('PAR',6),('רמקול',2)):
        for _ in range(n): m.click(f'#pl li:has-text("{t}") [data-d="1"]')
    btn(m,'saveE');btn(m,'tab][data-x=sk');shot(m);m.click('[data-a=planE][data-x=classic]');m.wait_for_selector('.pcv [data-o]');shot(m)
    n=lambda:m.locator('.pcv [data-o]').count();ok('template',n()==4)
    m.click('[data-pl]');ok('row of 6',n()==10);m.click('[data-pg]:has-text("רמקול")');ok('one speaker selected',n()==11 and m.is_visible('[data-pa=del]'))
    def center(sel): b=m.locator(sel).first.bounding_box();return b['x']+b['width']/2,b['y']+b['height']/2
    x,y=center('.pcv [data-o="11"] circle');m.mouse.move(x,y);m.mouse.down();m.mouse.move(x-60,y+40,steps=5);m.mouse.up()
    x2,y2=center('.pcv [data-o="11"] circle');ok('drag moves',abs(x2-(x-60))<8 and abs(y2-(y+40))<8);m.click('[data-pa=rr]');m.fill('#plb','<b>שמאל</b>');shot(m);ok('label escaped',m.locator('.pcv b').count()==0)
    m.click('[data-pa=dup]');m.click('[data-pa=dup]');ok('dup',n()==13);m.click('[data-pa=del]');ok('delete',n()==12);m.click('[data-pa=undo]');ok('undo',n()==13);m.click('[data-pa=redo]');ok('redo',n()==12)
    m.click('[data-pg]:has-text("ראש נע")');m.click('[data-pc="2"]');m.click('[data-pa=done]');m.click('[data-pa=light]');shot(m)
    m.click('[data-a=planX]');ok('exit asks first',m.locator('.pcv').count()==1);m.reload();m.wait_for_selector('.hero');m.click('main li [data-a=ev]');m.wait_for_timeout(400);btn(m,'tab][data-x=sk');m.click('[data-a=planE] >> nth=0');m.wait_for_selector('.pcv [data-o]');ok('unsaved plan restored',n()==13)
    btn(m,'planS');m.wait_for_timeout(300);d=sql("select jsonb_array_length(plan->'o') n,plan_rev r from events")[0];ok('saved',d=={'n':13,'r':1});m.click('[data-a=plight]');shot(m);ok('gap shown','ראש נע ספוט' in m.inner_text('.note'))
    btn(m,'plansync');ok('synced to gear',sql("select i.qty q from event_items i join models m on m.id=i.model_id where m.name like 'ראש%'")[0]['q']==1)
    with m.expect_download() as dl: m.click('[data-a=planpng]')
    dl.value.save_as('/home/claude/plan.png')
    m.click('[data-a=planE]');m.wait_for_selector('.pcv [data-o]');sql("update events set plan_rev=5");m.click('[data-pa=light]');btn(m,'planS');ok('conflict kept: '+m.inner_text('#toast'),'השתנתה' in m.inner_text('#toast') and m.locator('.pcv').count()==1)
    m.set_viewport_size({'width':1200,'height':800});m.wait_for_timeout(500);m.click('[data-pa=fit]');m.screenshot(path='/home/claude/pwide.png')
    print('errors',errs);ok('no page errors',not errs)
print('FAILED' if bad else 'ALL PASSED',bad)
