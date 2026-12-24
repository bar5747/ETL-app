// שרת בדיקות: מחקה את ה-API של Supabase מעל Postgres מקומי, עם אותן מיגרציות והרשאות
import {PGlite} from '@electric-sql/pglite';import http from 'http';import fs from 'fs';import path from 'path';import crypto from 'crypto';
const db=new PGlite();
await db.exec(`create role anon;create role authenticated;create schema auth;create schema storage;create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);create table storage.objects(id uuid default gen_random_uuid(),bucket_id text,name text);alter table storage.objects enable row level security;create publication supabase_realtime;create table auth.users(id uuid primary key,email text unique,pw text,raw_user_meta_data jsonb);
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('app.uid',true),'')::uuid$$;grant usage on schema auth,public to anon,authenticated;grant execute on function auth.uid() to anon,authenticated;`);
for(const f of fs.readdirSync('../supabase/migrations').sort())await db.exec(fs.readFileSync('../supabase/migrations/'+f,'utf8'));
const b64=o=>Buffer.from(JSON.stringify(o)).toString('base64url');
const sess=u=>{const exp=Math.floor(Date.now()/1e3)+3600;const user={id:u.id,aud:'authenticated',role:'authenticated',email:u.email,user_metadata:u.raw_user_meta_data,app_metadata:{},created_at:new Date().toISOString()};return{access_token:[b64({alg:'HS256',typ:'JWT'}),b64({sub:u.id,exp,role:'authenticated'}),'x'].join('.'),token_type:'bearer',expires_in:3600,expires_at:exp,refresh_token:u.id,user}};
const cors={'access-control-allow-origin':'*','access-control-allow-headers':'*','access-control-allow-methods':'*','access-control-expose-headers':'*'};
let lock=Promise.resolve();const one=f=>{const p=lock.then(f);lock=p.catch(()=>{});return p};
http.createServer((q,s)=>{let body='';q.on('data',c=>body+=c).on('end',()=>one(async()=>{
 const u=new URL(q.url,'http://x');if(u.pathname.startsWith('/storage/v1/')){s.writeHead(200,{...cors,'content-type':'application/json'});return s.end(JSON.stringify(u.pathname.includes('/sign/')?{signedURL:'/object/x.jpg'}:{Key:'x',Id:'x'}))}const J=(c,o)=>{s.writeHead(c,{...cors,'content-type':'application/json'});s.end(o===undefined?'':JSON.stringify(o))};
 if(q.method==='OPTIONS')return J(200,{});const d=body?JSON.parse(body):{};
 if(u.pathname==='/sql'){const r=await db.query(d.sql);return J(200,r.rows)}
 if(u.pathname.startsWith('/auth/v1/')){const p=u.pathname.slice(9);
  if(p==='signup'){if((await db.query('select 1 from auth.users where email=$1',[d.email])).rows.length)return J(422,{code:422,error_code:'user_already_exists',msg:'User already registered'});const r=await db.query('insert into auth.users values($1,$2,$3,$4) returning *',[crypto.randomUUID(),d.email,d.password,d.data]);return J(200,sess(r.rows[0]))}
  if(p==='token'){const r=u.searchParams.get('grant_type')==='password'?await db.query('select * from auth.users where email=$1 and pw=$2',[d.email,d.password]):await db.query('select * from auth.users where id=$1',[d.refresh_token]);return r.rows[0]?J(200,sess(r.rows[0])):J(400,{code:400,error_code:'invalid_credentials',msg:'Invalid login credentials'})}
  return J(204)}
 const t=(q.headers.authorization||'').slice(7).split('.')[1];let uid='';try{uid=JSON.parse(Buffer.from(t,'base64url')).sub||''}catch{}
 await db.exec(`select set_config('app.uid','${uid}',false);set role ${uid?'authenticated':'anon'}`);
 try{const n=u.pathname.slice(9),id=x=>{if(!/^[a-z_]+$/.test(x))throw Error('bad name');return x};let r;const a=[],w=[],ord=[];
  if(n.startsWith('rpc/')){const k=Object.keys(d);r=await db.query(`select * from ${id(n.slice(4))}(${k.map((x,i)=>`${id(x)}=>$${i+1}`).join(',')})`,k.map(x=>Array.isArray(d[x])&&['items','lines'].includes(x)?JSON.stringify(d[x]):d[x]));if(r.fields.length===1&&r.rows.length===1&&!['stock_status'].includes(n.slice(4)))return J(200,Object.values(r.rows[0])[0])}
  else{const cols=(u.searchParams.get('select')||'*').split(',').map(x=>x==='*'?x:id(x)).join(',');
   if(q.method==='POST'||q.method==='PATCH')for(const k in d)a.push(d[k]);const keys=Object.keys(d);
   for(const[k,v]of u.searchParams){if(['select','columns','limit','on_conflict'].includes(k))continue;if(k==='order'){for(const o of v.split(','))ord.push(id(o.split('.')[0])+(o.includes('.desc')?' desc':''));continue}if(!v.startsWith('eq.'))throw Error('filter');a.push(v.slice(3));w.push(`${id(k)}=$${a.length}`)}
   const W=w.length?' where '+w.join(' and '):'';
   if(q.method==='GET')r=await db.query(`select ${cols} from ${id(n)}${W}${ord.length?' order by '+ord:''}`,a);
   else if(q.method==='POST')r=await db.query(`insert into ${id(n)}(${keys.map(id)}) values(${keys.map((_,i)=>'$'+(i+1))}) ${(q.headers.prefer||'').includes('merge-duplicates')?` on conflict (${{staff_rates:'user_id',event_pay:'event_id,user_id'}[n]}) do update set ${keys.map(k=>`${id(k)}=excluded.${id(k)}`)}`:''} returning ${cols}`,a);
   else if(q.method==='DELETE')r=await db.query(`delete from ${id(n)}${W} returning ${cols}`,a);
   else if(q.method==='PATCH')r=await db.query(`update ${id(n)} set ${keys.map((k,i)=>`${id(k)}=$${i+1}`)}${W} returning ${cols}`,a)}
  J(200,r.rows)}catch(e){J(400,{message:e.message,code:e.code})}finally{await db.exec('reset role')}
 }).catch(e=>{console.error(e);s.writeHead(500,cors);s.end('{}')}))}).listen(9301,'127.0.0.1');
const H=Object.fromEntries(fs.readFileSync('../public/_headers','utf8').split('\n').slice(1).filter(Boolean).map(l=>{const i=l.indexOf(':');return[l.slice(0,i).trim(),l.slice(i+1).trim()]}));
const T={html:'text/html',js:'text/javascript',css:'text/css',png:'image/png',woff2:'font/woff2',json:'application/json',webmanifest:'application/manifest+json'};
http.createServer((q,s)=>{let f='../public'+new URL(q.url,'http://x').pathname;if(f.endsWith('/')||!fs.existsSync(f))f='../public/index.html';s.writeHead(200,{...H,'content-type':T[path.extname(f).slice(1)]||'text/plain'});s.end(fs.readFileSync(f))}).listen(9300,'127.0.0.1');
console.log('up');
