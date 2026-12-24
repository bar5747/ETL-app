// תמונות: ציוד לפי שם וקטגוריה, והבמה החיה
const KIND=[['stand',/חצובה|סטנד|מעמד|רגלי|stand|tripod/i],['case',/ארגז|קייס|ראק|case|rack|(^|\s)מגבר/i],['tape',/גאפה|גפר|טייפ|סרט|tape|gaffer/i],['cable',/כבל|מאריך|הארק|cable|xlr|powercon/i],['smoke',/עשן|הייז|haze|smoke|fog/i],['desk',/קונסול|מיקסר|mixer|console/i],['sub',/סאב|(^|[^a-z])sub/i],['mic',/מיקרופון|(^|[^a-z])mic/i],['spk',/רמקול|מוניטור|speaker/i],['head',/ראש נע|ראשים נעים|מובינג|moving|ספוט|spot|beam/i],['bar',/(^|\s)בר( |$)|פס לד|סטרוב|strobe|led ?bar/i],['par',/(^|[^a-z])par([^a-z]|$)|פנס/i],['screen',/מסך|מקרן|screen/i],['pwr',/לוח|ארון חשמל|גנרטור|מפסק/i],['truss',/טראס|truss|קורה|קורת/i],['deck',/במה|פודסט|deck/i]];
const CAT={'תאורה':'par','הגברה':'spk','חשמל וכבלים':'cable','במה וקונסטרוקציה':'truss','מתכלה':'tape'};
const kind=m=>KIND.find(([,r])=>r.test(m?.name||''))?.[0]||CAT[m?.category]||'case';
const icon=(m,big)=>`<span class="ic${big?' bg':''}"><img src="/gear/${kind(m)}.webp" alt="" width="64" height="64" decoding="async"></span>`;
/* הבמה: תמונה אחת חשוכה ואחת מוארת, ומעליהן קרני אור שזזות. מספר הפנסים הדולקים תלוי בהתקדמות.
   רכיב אחד משותף לכל המסכים, כדי שהתמונות לא יהבהבו כשהמסך מצויר מחדש. */
const F=[280,402,551,673,823,945,1094,1216],R=[[347,370],[508,372],[670,374],[830,374],[992,372],[1153,370]],C=['blue','amber','cyan'];
const ray=(x,y,c,i,k,base)=>`<g transform="translate(${x} ${y}) rotate(${base}) scale(${k})"><g class="lt" data-i="${i}"><g class="bm" style="--d:${-i*1.3}s;animation-duration:${5+i%4}s"><image href="/stage/${c}.webp" x="-170" y="-84" width="340" height="760"/></g></g></g>`;
let node;const make=()=>{node=document.createElement('div');node.innerHTML=`<svg viewBox="0 0 1500 1000" preserveAspectRatio="xMidYMin slice" aria-hidden="true"><image href="/stage/off.webp" width="1500" height="1000"/><image class="lit" href="/stage/on.webp" width="1500" height="1000"/>${R.map(([x,y],j)=>ray(x,y,C[j%2?2:1],j+3,.62,(j-2.5)*7)).join('')}${F.map((x,i)=>ray(x,190,C[i%2],i+1,1,i%2?6:-6)).join('')}</svg>`};
class Stage extends HTMLElement{connectedCallback(){if(!node)make();node.style.setProperty('--t',-(performance.now()/1e3%120)+'s');this.append(node);void node.offsetWidth;const n=+this.dataset.n;node.querySelector('.lit').style.opacity=n?.35+n/8*.65:0;for(const g of node.querySelectorAll('.lt'))g.classList.toggle('on',+g.dataset.i<=n)}}
customElements.define('etl-stage',Stage);
const stage=(f=1)=>{const n=Math.round(f*8);return`<etl-stage class="stage" data-n="${n}" role="img" aria-label="במה עם ${n} פנסים דולקים מתוך 8"></etl-stage>`};
export{icon,stage};
