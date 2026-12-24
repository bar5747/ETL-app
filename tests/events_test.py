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
    def shot(g): g.wait_for_timeout(600);w=g.evaluate('document.documentElement.scrollWidth');ok(f'width {N[0]}',w<=390);g.screenshot(path=f'/home/claude/e{N[0]}.png');N[0]+=1
    def toast(g): g.wait_for_timeout(350);return g.inner_text('#toast')
    def signup(g,n,e):
        g.click('[data-x=up]');g.fill('#uN',n);g.fill('#uE',e);g.fill('#uP','test-pass-123');g.click('form .btn')
    def btn(g,a,t=''): g.click(f'main [data-a={a}]');g.wait_for_timeout(500)
    st=lambda n:sql(f"select status s from events where name='{n}'")[0]['s']
    sql("insert into models(name,category,total,track,location,watts) values('פנס PAR 18×10W','תאורה',40,'qty','מדף א1',180),('רמקול','הגברה',8,'unit','רצפה ג1',500),('גאפה','מתכלה',30,'use','ארון ו1',0)") if False else None
    m=user();signup(m,'בר','a@x.co');m.wait_for_selector('nav .plus');shot(m)
    for n,c,q,t in(('פנס PAR 18×10W','תאורה',40,'qty'),('רמקול 12','הגברה',8,'unit'),('גאפה','מתכלה',30,'use')):
        m.click('nav [data-x=stock]');m.click('main [data-a=add]');m.fill('#mN',n);m.select_option('#mC',c);m.fill('#mQ',str(q));m.select_option('#mT',t);m.click('#addF .btn');m.wait_for_timeout(400)
    w=user();signup(w,'יוסי','b@x.co');w.wait_for_selector('[data-a=again]')
    m.click('nav [data-x=more]');m.click('main [data-x=team]');m.wait_for_selector('[data-a=act]');m.click('[data-a=act]');m.wait_for_selector('[data-a=setrole]');w.click('[data-a=again]');w.wait_for_selector('.hero')
    def build(name,par,spk,crew=True,today=True):
        m.click('nav .plus');m.click('main [data-a=newE]');m.wait_for_selector('#eN');m.fill('#eN',name)
        if today:
            d=m.evaluate("(()=>{const d=new Date();return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0')})()");m.fill('#eA',d);m.fill('#eB',d)
        m.fill('#eP','גן האירועים, קיסריה');m.wait_for_timeout(600)
        if crew: m.click('[data-a=crew]:has-text("יוסי")')
        for t,n in(('PAR',par),('רמקול',spk),('גאפה',2)):
            for _ in range(n): m.click(f'#pl li:has-text("{t}") [data-d="1"]')
    build('חתונה <i>x</i>',6,3)
    m.reload();m.wait_for_selector('nav .plus');m.click('nav .plus');m.click('main [data-a=newE]');m.wait_for_selector('#eN');ok('unsaved event restored',m.input_value('#eN')=='חתונה <i>x</i>' and m.locator('#pl .step b').first.inner_text()=='6')
    m.set_input_files('#eS',files=[{'name':'s.png','mimeType':'image/png','buffer':open('../public/icon-192.png','rb').read()}]);m.wait_for_timeout(700);ok('sketch upload: '+m.inner_text('#toast'),'הועלתה' in m.inner_text('#toast'))
    shot(m);btn(m,'saveE');ok('saved draft',st('חתונה <i>x</i>')=='draft');shot(m);ok('escaped',m.locator('main h1 i').count()==0)
    w.click('nav [data-x=events]');w.wait_for_timeout(400);ok('worker does not see draft','חתונה' not in w.inner_text('main'))
    btn(m,'approve');ok('approved',st('חתונה <i>x</i>')=='approved')
    build('מתחרה',1,6,crew=False);t=m.inner_text('#pl');ok('picker shows shortage','חסרים 1' in t);btn(m,'saveE');ok('cannot approve short',m.locator('[data-a=approve]').count()==0 and 'רק 5 פנויים' in m.inner_text('main'));shot(m);btn(m,'fit');btn(m,'approve');ok('fit+approve',st('מתחרה')=='approved')
    w.click('nav [data-x=events]');w.wait_for_timeout(400);w.click('main li:has-text("מתחרה") [data-a=ev]');w.wait_for_timeout(500);ok('worker not on crew has no actions',w.locator('[data-a=startpick]').count()==0)
    w.click('[data-a=back]');w.click('main li:has-text("חתונה") [data-a=ev]');w.wait_for_timeout(500);btn(w,'startpick')
    w.click('li:has-text("PAR") .tick');w.click('li:has-text("רמקול") .tick');w.click('li:has-text("רמקול") [data-d="-1"]');w.click('li:has-text("גאפה") .tick');w.wait_for_timeout(700);shot(w)
    ok('fast ticks saved',sql("select string_agg(picked::text,',' order by qty desc) p from event_items i join events e on e.id=i.event_id where e.name like 'חתונה%'")[0]['p']=='6,2,2');ok('worker cannot send out',w.locator('[data-a=sendout]').count()==0)
    m.click('nav [data-x=events]');m.wait_for_timeout(500);shot(m);m.click('main li:has-text("חתונה") [data-a=ev]');m.wait_for_timeout(500);btn(m,'sendout');ok('out',st('חתונה <i>x</i>')=='out')
    w.click('[data-a=back]');w.click('nav [data-x=events]');w.wait_for_timeout(400);w.click('main li:has-text("חתונה") [data-a=ev]');w.wait_for_timeout(500);btn(w,'startret')
    w.click('li:has-text("PAR") [data-a=rbad][data-d="1"]');w.fill('[data-fault]','לא נדלק');w.click('li:has-text("PAR") [data-a=allok]');w.click('li:has-text("רמקול") [data-a=rmis][data-d="1"]');w.click('li:has-text("רמקול") [data-a=allok]');w.click('li:has-text("גאפה") [data-a=rok][data-d="1"]');w.wait_for_timeout(700);shot(w)
    m.click('nav [data-x=events]');m.wait_for_timeout(400);m.click('main li:has-text("חתונה") [data-a=ev]');m.wait_for_timeout(500);btn(m,'closeE');ok('closed',st('חתונה <i>x</i>')=='closed');shot(m)
    ok('repair+missing',sql("select (select fault from repairs) f,(select count(*)::int from missing_items) m,(select total from models where name='גאפה') g")[0]=={'f':'לא נדלק','m':1,'g':29})
    m.click('nav [data-x=more]');m.click('main [data-x=lab]');m.wait_for_timeout(500);shot(m);m.click('[data-r=fixed]');m.wait_for_timeout(500);m.click('[data-r=written_off]');m.wait_for_timeout(200);ok('write-off asks first',sql("select resolved r from missing_items")[0]['r'] is None);m.click('[data-r=written_off]');m.wait_for_timeout(500);ok('lab done',sql("select (select stage from repairs) s,(select resolved from missing_items) r,(select total from models where name like 'רמקול%') t")[0]=={'s':'fixed','r':'written_off','t':7})
    m.click('nav [data-x=events]');m.wait_for_timeout(400);m.click('main li:has-text("מתחרה") [data-a=ev]');m.wait_for_timeout(500);btn(m,'reopen');ok('reopen',st('מתחרה')=='draft');btn(m,'editE');ok('edit keeps gear',m.input_value('#eN')=='מתחרה' and m.locator('#pl .err').count()==0);btn(m,'saveE');btn(m,'cancelE');btn(m,'cancelE');ok('cancel',st('מתחרה')=='cancelled')
    m.click('main li:has-text("חתונה") [data-a=ev]');m.wait_for_timeout(500);m.click('[data-x=info]');shot(m)
    print('errors',errs);ok('no page errors',not errs)
print('FAILED' if bad else 'ALL PASSED',bad)
