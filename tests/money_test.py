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
    def shot(g): g.wait_for_timeout(600);w=g.evaluate('document.documentElement.scrollWidth');ok(f'width {N[0]}',w<=390);g.screenshot(path=f'/home/claude/m{N[0]}.png');N[0]+=1
    def toast(g): g.wait_for_timeout(350);return g.inner_text('#toast')
    def signup(g,n,e):
        g.click('[data-x=up]');g.fill('#uN',n);g.fill('#uE',e);g.fill('#uP','test-pass-123');g.click('form .btn')
    def btn(g,a,t=''): g.click(f'main [data-a={a}]');g.wait_for_timeout(500)
    st=lambda n:sql(f"select status s from events where name='{n}'")[0]['s']
    sql("insert into models(name,category,total,track,location,watts) values('פנס PAR 18×10W','תאורה',40,'qty','מדף א1',180),('רמקול','הגברה',8,'unit','רצפה ג1',500),('גאפה','מתכלה',30,'use','ארון ו1',0)") if False else None
    import re,base64
    m=user();signup(m,'בר','a@x.co');m.wait_for_selector('nav .plus');w=user();signup(w,'יוסי','b@x.co');w.wait_for_selector('[data-a=again]');sql("update profiles set active=true")
    m.click('nav [data-x=more]');m.wait_for_timeout(400);m.click('main [data-x=team]');m.wait_for_timeout(500);y=sql("select id from profiles where full_name='יוסי'")[0]['id'];m.fill('#rate'+y,'900');m.keyboard.press('Tab');m.wait_for_timeout(500);ok('rate saved',float(sql("select per_event p from staff_rates")[0]['p'])==900);shot(m)
    m.click('nav .plus');m.click('main [data-a=qnew]');m.fill('#nN','נועה');m.fill('#qn','יום הולדת');m.click('[data-a=qadd][data-x="0"]');m.fill('#lp0','10000');m.fill('#qtr','ביטול עד 14 יום לפני.');btn(m,'qsave');btn(m,'qsend')
    T=m.evaluate("Object.values(JSON.parse(localStorage.getItem('etl-links')))[0]");png='data:image/png;base64,'+'A'*400;sql(f"select sign_quote('{T}','נועה','{png}',11800)")
    m.click('nav [data-x=more]');m.wait_for_timeout(500);m.click('main [data-x=money]');m.wait_for_timeout(500);ok('to collect','11,800' in m.inner_text('.cash'));shot(m)
    m.click('main .btn[data-x=pays]');m.wait_for_timeout(500);m.click('[data-a=pset]:has-text("מקדמה")');ok('deposit button',m.input_value('#yS')=='3540');m.click('#payF .btn');m.wait_for_timeout(500);ok('payment saved',float(sql("select sum(amount) s from payments")[0]['s'])==3540);shot(m)
    m.fill('#yS','8260.01');m.click('#payF .btn');m.wait_for_timeout(300);ok('cannot overpay',sql("select count(*)::int c from payments")[0]['c']==1)
    m.fill('#yS','60.05');m.click('#payF .btn');m.wait_for_timeout(500);ok('agorot','8,199.95' in m.inner_text('main'));btn(m,'pdel');ok('delete asks',sql("select count(*)::int c from payments")[0]['c']==2);btn(m,'pdel');ok('deleted',sql("select count(*)::int c from payments")[0]['c']==1)
    m.click('nav .plus');m.click('main [data-a=newX]');m.wait_for_selector('#expF');m.fill('#xT','<b>דלק</b>');m.fill('#xS','350.5');m.select_option('#xE',index=1);m.click('#expF .btn');m.wait_for_timeout(500);ok('expense',float(sql("select amount a from expenses where event_id is not null")[0]['a'])==350.5 and m.locator('main b b').count()==0)
    e=sql("select id from events")[0]['id'];sql(f"insert into event_crew values('{e}','{y}')");m.click('nav [data-x=more]');m.wait_for_timeout(500);m.click('main [data-x=money]');m.wait_for_timeout(500);ok('profit 8,749.50','8,749.50' in m.inner_text('main'));btn(m,'evm');shot(m);ok('event money tab','8,749.50' in m.inner_text('main'))
    m.fill('#pay'+y,'1000');m.keyboard.press('Tab');m.wait_for_timeout(500);ok('override pay','8,649.50' in m.inner_text('main'))
    sql(f"delete from event_pay");sql(f"update events set status='checking'");sql("update events set status='closed'");sql("update staff_rates set per_event=2000");m.click('[data-a=tab][data-x=money]');m.wait_for_timeout(500);ok('closed event keeps old pay','8,749.50' in m.inner_text('main'))
    btn(m,'qv');ok('payments inside quote','8,260' in m.inner_text('main'));shot(m)
    w.click('[data-a=again]');w.wait_for_selector('.hero');tk=w.evaluate("JSON.parse(localStorage.getItem(Object.keys(localStorage).find(k=>k.includes('auth-token')))).access_token")
    def call(path,data=None): 
        try: return json.load(urllib.request.urlopen(urllib.request.Request(API+path,json.dumps(data).encode() if data is not None else None,{'Authorization':'Bearer '+tk})))
        except urllib.error.HTTPError as x: return x.code
    import urllib.error
    ok('worker: no money',call('/rest/v1/rpc/money',{}) is None and all(call('/rest/v1/'+t)==[] for t in('payments','expenses','staff_rates','event_pay','quotes?select=id')));w.click('main li [data-a=ev]');w.wait_for_timeout(400);ok('worker: no money tab',w.locator('[data-x=money]').count()==0)
    print('errors',errs);ok('no page errors',not errs)
print('FAILED' if bad else 'ALL PASSED',bad)
