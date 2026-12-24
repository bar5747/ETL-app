import {URL_,KEY} from './config.js';
import {icon,stage,wide} from './art.js';
import events from './events.js';
import quotes from './quotes.js';
import money from './money.js';

const VER=5; // להעלות יחד עם version.json בכל עדכון
const db=window.supabase.createClient(URL_,KEY);
const $=s=>document.querySelector(s);
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const today=()=>{const d=new Date();return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`};
// מידות כמו 18×10W נשארות משמאל לימין גם בתוך עברית
const nm=m=>`<bdi>${esc(m.name).replace(/\d+×[\d.]+[A-Za-z]*/g,'<bdi dir="ltr">$&</bdi>')}</bdi>`;
const CATS=['תאורה','הגברה','חשמל וכבלים','במה וקונסטרוקציה','מתכלה'];
const TR={unit:'יחידה מזוהה',qty:'לפי כמות',use:'מתכלה'};
const ROLE={manager:'מנהל',lead:'ראש צוות',worker:'עובד'};

const S={me:null,v:{n:'events'},h:[],models:[],all:{},st:{},team:[],q:'',cat:'',added:[],mode:'in',busy:false};
const mgr=()=>S.me?.role==='manager';
const mod=id=>S.models.find(m=>m.id===id);

let tt;
const toast=(t,bad)=>{const e=$('#toast');e.textContent=t;e.className=bad?'on bad':'on';clearTimeout(tt);tt=setTimeout(()=>e.classList.remove('on'),bad?5000:2600)};
const ERR=[[/invalid login credentials/i,'האימייל או הסיסמה לא נכונים'],[/already registered|already exists/i,'כבר יש משתמש עם האימייל הזה. אפשר להיכנס'],[/email not confirmed/i,'צריך לאשר את האימייל לפני הכניסה'],
 [/password.*(least|short|weak|contain)|weak.?password/i,'הסיסמה חלשה מדי, צריך לפחות 8 תווים'],[/rate limit|too many/i,'יותר מדי ניסיונות. כדאי לנסות שוב בעוד כמה דקות'],[/valid(ate)? email|email.*invalid/i,'כתובת האימייל לא תקינה'],
 [/failed to fetch|network|load failed/i,'אין חיבור לשרת. השינוי לא נשמר'],[/jwt|not authenticated/i,'צריך להיכנס מחדש'],[/permission denied|row-level security/i,'אין לך הרשאה לפעולה הזאת']];
const heb=e=>{const m=String(e?.message||e||'');return /[א-ת]/.test(m)?m:(ERR.find(([r])=>r.test(m))?.[1]||'משהו השתבש, כדאי לנסות שוב')};
const ask=async p=>{const{data,error}=await p;if(error)throw error;return data};
// שומר מפני לחיצה כפולה ומציג כל שגיאה למשתמש
const run=async(f,b)=>{if(S.busy)return;S.busy=true;if(b)b.disabled=true;try{await f()}catch(e){console.error(e);toast(heb(e),true)}finally{S.busy=false;if(b?.isConnected)b.disabled=false}};

/* ---------- נתונים ---------- */
const loadStock=async()=>{const d=today();const[m,s]=await Promise.all([ask(db.from('models').select('*').eq('archived',false).order('name')),ask(db.rpc('stock_status',{a:d,b:d}))]);
 S.models=m.sort((a,b)=>CATS.indexOf(a.category)-CATS.indexOf(b.category)||a.name.localeCompare(b.name,'he'));S.st=Object.fromEntries(s.map(x=>[x.model_id,x]))};
const loadTeam=async()=>{S.team=await ask(db.from('profiles').select('id,full_name,role,active').order('created_at'))};
const loadMe=async uid=>{const r=await ask(db.from('profiles').select('id,full_name,role,active').eq('id',uid));if(S.me?.id===uid)S.me=r[0]||null};
const refresh=async()=>{if(!S.me)return;await loadMe(S.me.id);if(S.me?.active){await Promise.all([loadStock(),loadTeam(),EV.loadEvents(),QU.load(),MN.load()]);EV.start()}};

/* ---------- מסכים ---------- */
const go=(n,o={})=>{S.h.push(S.v);S.h=S.h.slice(-20);S.v={n,...o};draw();scrollTo(0,0);fx()};
const fx=()=>{const m=$('#app');m.classList.remove('in');void m.offsetWidth;m.classList.add('in')};
const bk='<button class="back" data-a="back">חזרה</button>';
const num=m=>{const s=S.st[m.id]||{free:m.total,in_repair:0,missing:0};return{free:Math.max(0,s.free),rep:s.in_repair,mis:s.missing,ev:Math.max(0,m.total-Math.max(0,s.free)-s.in_repair-s.missing)}};
const bar=m=>{const n=num(m),T=m.total||1;return`<span class="bar">${[[n.free,'var(--ok)'],[n.ev,'#5cc8ff'],[n.rep,'var(--warn)'],[n.mis,'var(--bad)']].map(([v,c])=>`<i style="width:${v/T*100}%;background:${c}"></i>`).join('')}</span>`};
const list=()=>{const q=S.q.trim().toLowerCase(),l=S.models.filter(m=>(!S.cat||m.category===S.cat)&&(m.name+' '+m.location).toLowerCase().includes(q));
 return l.map(m=>`<li><button data-a="item" data-x="${m.id}"><span class="row">${icon({cat:CATS.includes(m.category)?m.category:'מתכלה'})}<span class="g"><b>${nm(m)}</b><br><span class="s">${esc(m.location||'ללא מיקום')}</span></span><span class="big">${num(m).free}<small>מתוך ${m.total}</small></span></span>${bar(m)}</button></li>`).join('')||`<li class="it">${S.models.length?'לא נמצא ציוד מתאים.':'המלאי עוד ריק.'}</li>`};
const fields=m=>`<label>שם ודגם<input id="mN" required maxlength="120" autocomplete="off" value="${esc(m.name)}" placeholder="לדוגמה: פנס PAR לד"></label><div class="two"><label>קטגוריה<select id="mC">${CATS.map(c=>`<option ${c===m.category?'selected':''}>${c}</option>`).join('')}</select></label><label>כמות כוללת<input id="mQ" type="number" inputmode="numeric" min="0" max="100000" step="1" required value="${m.total}"></label><label>איך עוקבים<select id="mT">${Object.entries(TR).map(([k,v])=>`<option value="${k}" ${k===m.track?'selected':''}>${v}</option>`).join('')}</select></label><label>מיקום במחסן<input id="mL" maxlength="80" autocomplete="off" value="${esc(m.location)}"></label><label>הספק ליחידה בוואט<input id="mW" type="number" inputmode="numeric" min="0" max="100000" step="1" value="${m.watts||''}"></label></div>`;
const V={
auth(){const up=S.mode==='up';return `<div class="auth"><div class="show">${stage(1)}</div><h1>${up?'פתיחת משתמש':'כניסה'}</h1><form id="${up?'upF':'inF'}">${up?'<label>שם מלא<input id="uN" required minlength="2" maxlength="80" autocomplete="name"></label>':''}<label>אימייל<input id="uE" type="email" required autocomplete="${up?'email':'username'}" dir="ltr"></label><label>סיסמה<input id="uP" type="password" required ${up?'minlength="8" autocomplete="new-password"':'autocomplete="current-password"'} dir="ltr"></label>${up?'<p class="s" style="margin-top:8px">לפחות 8 תווים.</p>':''}<div class="acts"><button class="btn">${up?'פתיחת משתמש':'כניסה'}</button></div></form><button class="back" data-a="mode" data-x="${up?'in':'up'}">${up?'כבר יש לי משתמש':'משתמש חדש'}</button></div>`},
wait(){return `<div class="auth"><div class="show">${stage(.25)}</div><h1>המשתמש ממתין לאישור</h1><p>המנהל צריך להפעיל אותך במסך הצוות. אחרי שיאשר, לוחצים על בדיקה מחדש.</p><div class="acts"><button class="btn" data-a="again">בדיקה מחדש</button><button class="btn alt" data-a="out">יציאה</button></div></div>`},
stock(){const t=S.models.reduce((a,m)=>a+m.total,0);return `<div class="row"><h1 class="g">מלאי</h1>${mgr()?'<button class="btn" data-a="add">הוספת ציוד</button>':''}</div><p class="s">${S.models.length} דגמים, ${t.toLocaleString('he-IL')} יחידות. הפנויים מחושבים להיום.</p><input id="q" type="search" placeholder="חיפוש לפי שם או מיקום" aria-label="חיפוש במלאי" value="${esc(S.q)}"><div class="chips cats">${['',...CATS].map(k=>`<button aria-pressed="${S.cat===k}" data-a="cat" data-x="${k}">${k||'הכול'}</button>`).join('')}</div><ul class="list" id="sl" style="margin-top:12px">${list()}</ul>`},
item(){const m=mod(S.v.id);if(!m)return `${bk}<h1>הפריט לא נמצא</h1>`;const n=num(m);
 return `${bk}<div class="row" style="margin:6px 0">${icon({cat:CATS.includes(m.category)?m.category:'מתכלה'})}<h1 class="g">${nm(m)}</h1></div><p class="s">${esc(m.category)} · ${TR[m.track]} · ${esc(m.location||'ללא מיקום')}</p><p style="font:600 72px/1 Fredoka,Rubik,sans-serif;margin:18px 0 0">${n.free} <span style="font-size:18px;font-weight:400">פנויים היום מתוך ${m.total}</span></p>${bar(m)}<p class="s">באירועים ${n.ev}, בתיקון ${n.rep}, חסרים ${n.mis}</p>${mgr()?`<h2>עריכה</h2><form id="editF">${fields(m)}<div class="acts"><button class="btn">שמירה</button><button type="button" class="btn alt bd" data-a="del">${S.v.sure?'לחיצה נוספת תסיר מהמלאי':'הסרה מהמלאי'}</button></div></form>`:''}`},
add(){return `${bk}<h1>הוספת ציוד</h1><p class="s">נשארים במסך אחרי כל שמירה, כדי לספור את כל המחסן ברצף.</p><form id="addF">${fields({name:'',category:S.last?.category||CATS[0],total:1,track:S.last?.track||'qty',location:S.last?.location||'',watts:0})}<div class="acts"><button class="btn">שמירה והוספת הבא</button></div></form>${S.added.length?`<h2>נוספו עכשיו</h2><ul class="list">${S.added.map(m=>`<li class="it row"><b class="g">${nm(m)}</b>${m.total} יח׳</li>`).join('')}</ul>`:''}`},
team(){const w=S.team.filter(p=>!p.active);return `<h1>צוות</h1><p class="s">עובד חדש נכנס לאותה כתובת, בוחר "משתמש חדש", ואז מופיע כאן להפעלה.</p><ul class="list" style="margin-top:14px">${[...w,...S.team.filter(p=>p.active)].map(p=>`<li class="it"><div class="row"><span class="ic" style="background:${p.active?'#74e39a':'#ffd23f'};font:600 24px Fredoka,Rubik">${esc(p.full_name[0]||'?')}</span><span class="g"><b>${esc(p.full_name)}</b><br><span class="s">${p.active?ROLE[p.role]:'ממתין להפעלה'}${p.id===S.me.id?', זה אתה':''}</span></span>${mgr()&&p.id!==S.me.id?`<button class="btn ${p.active?'alt':''}" data-a="act" data-x="${p.id}">${p.active?'השבתה':'הפעלה'}</button>`:''}</div>${mgr()&&p.active&&p.id!==S.me.id?`<div class="chips">${Object.entries(ROLE).map(([k,v])=>`<button aria-pressed="${p.role===k}" data-a="setrole" data-x="${p.id}" data-r="${k}">${v}</button>`).join('')}</div>`:''}${mgr()&&p.active?S.rateBox(p):''}</li>`).join('')}</ul><div class="acts"><button class="btn alt" data-a="out">יציאה מהמשתמש</button></div>`}
};
const IC={quotes:'<path d="M6 3h9l4 4v14H6zM9 12h7M9 16h5"/>',more:'<path d="M3 8h18v12H3zM8 8V4h8v4M3 13h18"/>',events:'<path d="M4 6h16v15H4zM4 11h16M8 3v5M16 3v5"/>',lab:'<path d="M14 7a4 4 0 0 1 5-4l-2 3 2 2 3-2a4 4 0 0 1-5 5L8 20a2 2 0 0 1-4-4z"/>',stock:'<path d="M3 8l9-5 9 5v9l-9 5-9-5zM3 8l9 5 9-5M12 13v9"/>',team:'<circle cx="9" cy="8" r="3"/><circle cx="17" cy="9" r="2.5"/><path d="M3 20q0-7 6-7t6 7M16 14q5 0 5 6"/>'};
const draw=()=>{const on=!!S.me?.active,n=!S.me?'auth':!on?'wait':S.v.n;$('#app').classList.remove('in');
 $('#who').textContent=on?S.me.full_name:'';$('#nav').hidden=!on;$('#nav').style.display=on?'':'none';
 const cur={item:'stock',add:'stock',event:'events',edit:'events',plan:'events',quote:'quotes',qedit:'quotes',lab:'more',clients:'more',client:'more',setup:'more',money:'more',pays:'more',exps:'more',plus:'',...(mgr()?{team:'more'}:{})}[S.v.n]??S.v.n,b=(k,t)=>`<button data-a="nav" data-x="${k}" ${cur===k?'aria-current="page"':''}><svg viewBox="0 0 24 24" aria-hidden="true">${IC[k]}</svg>${t}</button>`;
 $('#nav').innerHTML=b('events','אירועים')+b('stock','מלאי')+(mgr()?'<button class="plus" data-a="plus" aria-label="אירוע, הצעת מחיר או ציוד חדש"><svg viewBox="0 0 24 24"><path d="M12 5v14M5 12h14"/></svg></button>'+b('quotes','הצעות')+b('more','ניהול'):b('team','צוות'));
 document.body.classList.toggle('planning',on&&n==='plan');$('#app').innerHTML=(V[n]||V.events)()};

/* ---------- פעולות ---------- */
let EV,QU,MN;
const form=()=>({name:$('#mN').value.trim(),category:$('#mC').value,total:Math.trunc(+$('#mQ').value),track:$('#mT').value,location:$('#mL').value.trim(),watts:Math.trunc(+$('#mW').value||0)});
const A={
 nav(x){S.h=[];S.v={n:x};draw();scrollTo(0,0);fx();refresh().then(()=>{if(S.v.n===x&&!document.activeElement?.matches('input,select'))draw()}).catch(e=>toast(heb(e),true))},
 back(){S.v=S.h.pop()||{n:'events'};draw();scrollTo(0,0);fx()},item(x){go('item',{id:x})},cat(x){S.cat=x;draw()},add(){S.added=[];go('add')},
 mode(x){S.mode=x;draw();fx()},
 again:(x,b)=>run(async()=>{await refresh();draw();if(!S.me?.active)toast('עדיין ממתין לאישור')},b),
 out:(x,b)=>run(async()=>{EV.stop();await db.auth.signOut({scope:'local'});S.me=null;S.models=[];S.team=[];S.ev=[];S.items=[];S.d=null;S.qs=[];S.cl=[];S.q1=null;S.qd=null;S.mo={quotes:[],events:[],payments:[],expenses:[],rates:{},pay:[]};S.v={n:'events'};S.h=[];draw()},b),
 act:(x,b)=>run(async()=>{const p=S.team.find(p=>p.id===x),r=await ask(db.from('profiles').update({active:!p.active}).eq('id',x).select('id'));if(!r.length)throw Error('השינוי לא נשמר');await loadTeam();draw();toast(p.active?'המשתמש הושבת':'המשתמש הופעל')},b),
 setrole:(x,b)=>run(async()=>{const r=await ask(db.from('profiles').update({role:b.dataset.r}).eq('id',x).select('id'));if(!r.length)throw Error('השינוי לא נשמר');await loadTeam();draw();toast('התפקיד עודכן')},b),
 del(x,b){const m=mod(S.v.id),n=num(m);if(n.ev||n.rep||n.mis)return toast('אי אפשר להסיר ציוד שנמצא באירוע, בתיקון או חסר',true);if(!S.v.sure){S.v.sure=1;b.textContent='לחיצה נוספת תסיר מהמלאי';return}
  run(async()=>{const r=await ask(db.from('models').update({archived:true}).eq('id',m.id).select('id'));if(!r.length)throw Error('השינוי לא נשמר');await loadStock();S.h=[];S.v={n:'stock'};draw();toast('הוסר מהמלאי')},b)}
};
const F={
 inF:b=>run(async()=>{const d=await ask(db.auth.signInWithPassword({email:$('#uE').value.trim(),password:$('#uP').value}));await enter(d.user)},b),
 upF:b=>run(async()=>{const d=await ask(db.auth.signUp({email:$('#uE').value.trim(),password:$('#uP').value,options:{data:{full_name:$('#uN').value.trim()},emailRedirectTo:location.origin}}));
  if(!d.session){S.mode='in';draw();return toast('שלחנו אימייל לאישור. אחרי האישור אפשר להיכנס')}await enter(d.user)},b),
 addF:b=>run(async()=>{const f=form();if(!f.name)throw Error('חסר שם');const m=(await ask(db.from('models').insert(f).select()))[0];S.last=m;S.added.unshift(m);await loadStock();draw();$('#mN').focus();toast('נוסף למלאי')},b),
 editF:b=>run(async()=>{const f=form(),m=mod(S.v.id),n=num(m);if(!f.name)throw Error('חסר שם');if(f.total<n.ev+n.rep+n.mis)throw Error(`אי אפשר לרדת מתחת ל-${n.ev+n.rep+n.mis}, כי הציוד הזה בשימוש, בתיקון או חסר`);
  const r=await ask(db.from('models').update(f).eq('id',m.id).select('id'));if(!r.length)throw Error('השינוי לא נשמר');await loadStock();draw();toast('נשמר')},b)
};
EV=events({S,db,$,esc,nm,ask,run,toast,heb,go,draw,fx,mgr,mod,bk,CATS,icon,stage,today,loadStock});Object.assign(V,EV.V);Object.assign(A,EV.A);
QU=quotes({S,db,$,ask,run,toast,go,draw,fx,bk,mgr});Object.assign(V,QU.V);Object.assign(A,QU.A);Object.assign(F,QU.F);
MN=money({S,db,$,ask,run,toast,go,draw,bk,mgr});Object.assign(V,MN.V);Object.assign(A,MN.A);Object.assign(F,MN.F);
const enter=async u=>{S.mode='in';S.me={id:u.id};await refresh();S.v={n:'events'};S.h=[];draw();fx()};

document.addEventListener('click',e=>{const b=e.target.closest('[data-a]');if(b&&!b.disabled)A[b.dataset.a](b.dataset.x,b)});
document.addEventListener('submit',e=>{e.preventDefault();F[e.target.id]?.(e.target.querySelector('.btn'))});
document.addEventListener('input',e=>{if(e.target.id==='q'){S.q=e.target.value;$('#sl').innerHTML=list()}});
const net=()=>{$('#net').hidden=navigator.onLine};addEventListener('online',net);addEventListener('offline',net);net();
const PUB=location.pathname==='/q'; // עמוד הלקוח מצייר את עצמו
wide.addEventListener('change',()=>{if(!PUB&&!S.me?.active)draw()});
// חוזרים לאפליקציה: מרעננים, אלא אם ממלאים טופס
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'&&S.me?.active&&!EV.busy()&&!S.busy&&!document.activeElement?.matches('input,textarea,select')){const v=S.v;if(v.n==='event')EV.openE(v.id).then(()=>{if(S.v===v)draw()}).catch(()=>{});else if(v.n==='quote')QU.open(v.id).then(()=>{if(S.v===v)draw()}).catch(()=>{});else if(['events','stock','team','lab','quotes','more','money'].includes(v.n))refresh().then(()=>{if(S.v===v)draw()}).catch(()=>{})}});
// גרסה חדשה: מציעים לרענן, לא מרעננים לבד באמצע עבודה
const fresh=async()=>{try{const r=await fetch('/version.json',{cache:'no-store'});if(r.ok&&(await r.json()).v>VER)$('#upd').hidden=false}catch{}};
if(!PUB){$('#upd').onclick=()=>location.reload();fresh();setInterval(fresh,120000);document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible')fresh()})}
db.auth.onAuthStateChange(ev=>{if(!PUB&&ev==='SIGNED_OUT'&&S.me){S.me=null;draw()}});
if(PUB)(await import('./sign.js')).default(db,toast,heb);
else (async()=>{try{const{data}=await db.auth.getSession();if(data.session)await enter(data.session.user);else draw()}catch(e){console.error(e);$('#app').innerHTML='<div class="load"><div style="text-align:center"><p>לא הצלחנו להתחבר לשרת.</p><button class="btn" id="re">ניסיון נוסף</button></div></div>';$('#re').onclick=()=>location.reload()}})();
