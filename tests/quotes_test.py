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
    def shot(g): g.wait_for_timeout(600);w=g.evaluate('document.documentElement.scrollWidth');ok(f'width {N[0]}',w<=390);g.screenshot(path=f'/home/claude/q{N[0]}.png');N[0]+=1
    def toast(g): g.wait_for_timeout(350);return g.inner_text('#toast')
    def signup(g,n,e):
        g.click('[data-x=up]');g.fill('#uN',n);g.fill('#uE',e);g.fill('#uP','test-pass-123');g.click('form .btn')
    def btn(g,a,t=''): g.click(f'main [data-a={a}]');g.wait_for_timeout(500)
    st=lambda n:sql(f"select status s from events where name='{n}'")[0]['s']
    sql("insert into models(name,category,total,track,location,watts) values('פנס PAR 18×10W','תאורה',40,'qty','מדף א1',180),('רמקול','הגברה',8,'unit','רצפה ג1',500),('גאפה','מתכלה',30,'use','ארון ו1',0)") if False else None
    import re,urllib.parse
    m=user();signup(m,'בר','a@x.co');m.wait_for_selector('nav .plus');m.click('nav [data-x=more]');shot(m);m.click('main [data-x=setup]');m.fill('#bI','123456789');m.click('#bizF .btn');m.wait_for_timeout(400);ok('business saved',sql("select tax_id t from business")[0]['t']=='123456789')
    m.click('nav .plus');shot(m);m.click('main [data-a=qnew]');m.fill('#nN','נועה <b>ברק</b>');m.fill('#nP','050-555-0123');m.fill('#nM','noa@example.com');m.fill('#qn','יום הולדת 40');m.fill('#qp','גבעתיים')
    m.click('[data-a=qadd][data-x="0"]');m.fill('#lp0','4500');m.click('[data-a=qadd][data-x="1"]');m.fill('#lq1','2');m.fill('#lp1','5500');m.fill('#qd1','10');ok('live total','16,461' in m.inner_text('#qsum'));shot(m)
    m.reload();m.wait_for_selector('nav .plus');m.click('nav .plus');m.click('main [data-a=qnew]');ok('unsaved quote restored',m.input_value('#qn')=='יום הולדת 40' and m.input_value('#lp1')=='5500')
    btn(m,'qsave');ok('saved',sql("select status s from quotes")[0]['s']=='draft' and m.locator('main b b').count()==0);btn(m,'qsend');ok('blocked by terms: '+m.inner_text('#toast'),'תנאים' in m.inner_text('#toast'))
    btn(m,'qedit');m.fill('#qtr','ביטול עד 14 יום לפני האירוע: ללא עלות.');btn(m,'qsave');btn(m,'qsend');shot(m)
    h1=m.get_attribute('a[href*="wa.me"]','href');h2=m.get_attribute('a[href^="mailto"]','href');L=re.search(r'http\S+/q#[0-9a-f]{64}',urllib.parse.unquote(h1)).group(0)
    ok('whatsapp',h1.startswith('https://wa.me/972505550123?text='));ok('mail',h2.startswith('mailto:noa%40example.com?subject=') and L in urllib.parse.unquote(h2))
    c=b.new_context(viewport={'width':390,'height':844});g=c.new_page();g.on('pageerror',lambda e:errs.append(str(e)));calls=[]
    def hh(r): u=r.request.url.split('.supabase.co',1)[1];calls.append(u);r.fulfill(response=r.fetch(url=API+u))
    c.route('**://*.supabase.co/**',hh);g.goto(L);g.wait_for_selector('#sigF');shot(g);ok('client sees no app',not g.is_visible('nav') and '16,461' in g.inner_text('.paper'))
    g.fill('#sN','נועה ברק');g.check('#sC');g.click('#go');ok('signature required','לחתום' in toast(g))
    g.locator('#sig').scroll_into_view_if_needed();q=g.locator('#sig').bounding_box();g.mouse.move(q['x']+60,q['y']+90);g.mouse.down()
    import math
    for i in range(40):g.mouse.move(q['x']+60+i*5,q['y']+90+40*math.sin(i/3))
    g.mouse.up();shot(g);g.click('#go');g.wait_for_selector('.sg img');g.wait_for_timeout(300);shot(g);ok('signed',sql("select (select status from quotes) s,(select signer from quote_signatures) n,(select name from events) e")[0]=={'s':'signed','n':'נועה ברק','e':'יום הולדת 40'})
    ok('copy shows signature',g.evaluate("document.querySelector('.sg img').naturalWidth")>50);g.reload();g.wait_for_selector('.sg');ok('link shows signed copy',g.locator('#sigF').count()==0);ok('customer calls only public functions',all(re.match(r'/rest/v1/rpc/(public_quote|public_signature|sign_quote)$',x) for x in calls))
    g.emulate_media(media='print');g.pdf(path='/home/claude/quote.pdf',format='A4');g.emulate_media(media='screen');g.set_viewport_size({'width':1000,'height':800});g.wait_for_timeout(300);ok('resize/print keeps the quote',g.locator('.paper .sg').count()==1 and g.locator('#inF').count()==0);g.set_viewport_size({'width':390,'height':844})
    g.goto('about:blank');g.goto(L[:-3]+'000');g.wait_for_selector('h1');ok('bad link','לא פעיל' in g.inner_text('h1'))
    m.click('nav [data-x=quotes]');m.wait_for_timeout(500);shot(m);m.click('main li button');m.wait_for_timeout(500);ok('manager sees signature',m.locator('.sg img').count()==1 and m.locator('[data-a=qedit]').count()==0);btn(m,'ev');ok('opens event',m.inner_text('h1')=='יום הולדת 40')
    m.click('nav [data-x=quotes]');m.wait_for_timeout(400);m.click('main li button');m.wait_for_timeout(400);btn(m,'qdup');btn(m,'qsave');btn(m,'qsend');btn(m,'qback');btn(m,'qback');ok('back to draft kills link',sql("select status s,token_hash t from quotes order by no desc")[0]=={'s':'draft','t':None})
    w=user();signup(w,'יוסי','b@x.co');w.wait_for_selector('[data-a=again]');sql("update profiles set active=true");w.click('[data-a=again]');w.wait_for_selector('.hero');ok('worker has no quotes',w.locator('nav [data-x=quotes]').count()==0)
    print('errors',errs);ok('no page errors',not errs)
print('FAILED' if bad else 'ALL PASSED',bad)
