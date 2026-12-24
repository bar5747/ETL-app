// עמוד הלקוח: קריאת ההצעה וחתימה. נפתח מקישור אישי, בלי הרשמה.
import {paper,cur,esc} from './paper.js';
import {stage} from './art.js';
export default async function(db,toast,heb){
 const app=document.querySelector('#app'),$=s=>document.querySelector(s),token=location.hash.slice(1);
 document.body.classList.add('cust');document.title='הצעת מחיר, ETL productions';$('.top b').textContent='';
 const msg=(h,t)=>{app.innerHTML=`<div class="auth"><div class="show">${stage(.2)}</div><h1>${h}</h1><p>${t}</p></div>`};
 const pdf='<div class="acts noprint"><button class="btn alt" id="pr">הדפסה או שמירה כ-PDF</button></div>';
 const load=async()=>{if(!/^[0-9a-f]{64}$/.test(token))return msg('הקישור לא תקין','כדאי לבקש מ-ETL productions קישור חדש.');
  const{data:q,error}=await db.rpc('public_quote',{token});if(error){app.innerHTML='<div class="load"><div style="text-align:center"><p>לא הצלחנו לטעון את ההצעה.</p><button class="btn" id="re">ניסיון נוסף</button></div></div>';$('#re').onclick=load;return}
  if(!q)return msg('הקישור כבר לא פעיל','ייתכן שההצעה עודכנה ונשלח קישור חדש.');if(q.status==='expired')return msg('תוקף ההצעה הסתיים','אפשר לפנות ל-ETL productions ולקבל הצעה מעודכנת.');
  if(q.status==='signed'){const{data:s}=await db.rpc('public_signature',{token});app.innerHTML=`<div class="show noprint" style="position:static">${stage(1)}</div><h1 class="noprint" style="text-align:center">ההצעה נחתמה, תודה!</h1><p class="s noprint" style="text-align:center">ETL productions קיבלו את האישור. כדאי לשמור עותק.</p>${pdf}${paper(q.document,{png:s||'',signer:q.signer,at:q.signed_at})}`;$('#pr').onclick=()=>print();scrollTo(0,0);return}
  const d=q.document;app.innerHTML=`<h1>הצעת מחיר</h1><p class="s">אפשר לקרוא, ולחתום למטה באצבע.</p>${paper(d)}<form id="sigF"><h2>אישור וחתימה</h2><label>שם מלא<input id="sN" autocomplete="name" required minlength="2" maxlength="120"></label><label style="margin-bottom:6px">חתימה באצבע</label><canvas id="sig" aria-label="אזור חתימה"></canvas><button type="button" class="back" id="clr">ניקוי החתימה</button><label class="ck"><input type="checkbox" id="sC" required>קראתי את ההצעה והתנאים, ואני מאשר/ת אותם</label><p class="s" style="margin-top:12px">בחתימה נשמרים השם, החתימה, מועד החתימה, סוג הדפדפן ונוסח ההצעה.</p><div class="acts"><button class="btn" id="go">אישור וחתימה על ${cur(d.totals.total)}</button></div></form>`;
  const c=$('#sig');let x,n=0,on=false;const init=()=>{const k=devicePixelRatio||1;c.width=c.clientWidth*k;c.height=c.clientHeight*k;x=c.getContext('2d');x.scale(k,k);x.lineWidth=3;x.lineCap=x.lineJoin='round';x.strokeStyle='#111';n=0};init();
  const at=e=>{const r=c.getBoundingClientRect();return[e.clientX-r.left,e.clientY-r.top]};c.onpointerdown=e=>{e.preventDefault();document.activeElement?.blur?.();c.setPointerCapture(e.pointerId);on=true;x.beginPath();x.moveTo(...at(e))};c.onpointermove=e=>{if(on){x.lineTo(...at(e));x.stroke();n++}};c.onpointerup=c.onpointercancel=()=>{on=false};$('#clr').onclick=init;
  $('#sigF').onsubmit=async e=>{e.preventDefault();if(n<8)return toast('צריך לחתום באצבע במסגרת הלבנה',true);const b=$('#go');if(b.disabled)return;b.disabled=true;
   // מקטינים את החתימה לגודל אחיד לפני השמירה
   const o=document.createElement('canvas'),k=Math.min(1,900/c.width);o.width=c.width*k;o.height=c.height*k;o.getContext('2d').drawImage(c,0,0,o.width,o.height);
   const{error}=await db.rpc('sign_quote',{token,signer:$('#sN').value.trim(),signature_png:o.toDataURL('image/png'),seen_total:d.totals.total,user_agent:navigator.userAgent});if(error){b.disabled=false;return toast(heb(error),true)}await load()}};
 await load();addEventListener('hashchange',()=>location.reload());
}
