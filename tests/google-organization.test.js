import {PGlite} from '@electric-sql/pglite';
import fs from 'node:fs';
import assert from 'node:assert/strict';
import {test} from 'node:test';
const read=name=>fs.readFileSync(new URL('../supabase/'+name,import.meta.url),'utf8');
test('Google organization registration preserves roles, accounts and moderation',async()=>{
 const db=new PGlite();
 try{
 await db.exec(`
 create role anon; create role authenticated; create role service_role;
 create schema auth;
 create table auth.users(id uuid primary key,email text,raw_user_meta_data jsonb,raw_app_meta_data jsonb,email_confirmed_at timestamptz);
 create table auth.identities(user_id uuid references auth.users(id),provider text);
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
 grant usage on schema auth to anon,authenticated;
 grant execute on function auth.uid() to anon,authenticated;
 create schema storage;
 create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
 create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text);
 alter table storage.objects enable row level security;
 create function storage.foldername(name text) returns text[] language sql immutable as $$select string_to_array(name,'/')$$;
 grant usage on schema storage to anon,authenticated;
 grant select,insert,delete on storage.objects to authenticated;
 grant select on storage.objects to anon;
 `);
 for(const name of ['001_schema.sql','003_external_feeds.sql','004_local_community.sql','005_google_profile_names.sql','006_google_organization.sql'])await db.exec(read(name));
 const id=n=>'20000000-0000-4000-8000-'+String(n).padStart(12,'0');
 async function user(n,provider='google',confirmed=true,role='volunteer'){
  await db.query('insert into auth.users values($1,$2,$3::jsonb,$4::jsonb,$5)',[id(n),n+'@test.invalid',JSON.stringify({full_name:'Member '+n,role}),JSON.stringify({provider}),confirmed?'2026-01-01T00:00:00Z':null]);
  await db.query('insert into auth.identities values($1,$2)',[id(n),provider]);
 }
 async function as(n,role='authenticated'){
  await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[n?id(n):'']);await db.exec('set role '+role);
 }
 const register=(name='Test organization',confirm=true)=>db.query('select public.register_google_organization($1,$2) as id',[name,confirm]);
 await user(1);await user(2,'email');await user(3,'google',false);await user(4);await user(5);await user(6,'email',true,'organization');await user(7);await user(8);
 await db.query('insert into public.platform_admins(user_id) values($1)',[id(4)]);
 await db.query('update public.profiles set suspended=true where id=$1',[id(5)]);
 await as(null,'anon');await assert.rejects(register(),/permission denied/);
 await as(2);await assert.rejects(register(),/confirmed Google/);
 await as(3);await assert.rejects(register(),/confirmed Google/);
 await as(4);await assert.rejects(register(),/Administrator accounts/);
 await as(5);await assert.rejects(register(),/Active account/);
 await as(1);await assert.rejects(register('Test',false),/confirmation required/);
 await assert.rejects(register('   '),/organization name/);
 await assert.rejects(register('x'.repeat(101)),/organization name/);
 const org=(await register()).rows[0].id;
 assert.equal((await register('New name')).rows[0].id,org);
 await assert.rejects(db.query("select public.review_organization($1,'verified')",[org]),/Administrator required/);
 await assert.rejects(db.query("update public.organizations set status='verified' where id=$1",[org]),/permission denied/);
 await as(null,'anon');assert.equal((await db.query('select * from public.organizations where id=$1',[org])).rows.length,0);
 await db.exec('reset role');
 assert.equal((await db.query('select role from public.profiles where id=$1',[id(1)])).rows[0].role,'organization');
 assert.equal((await db.query('select name,status from public.organizations where id=$1',[org])).rows[0].status,'pending');
 assert.equal((await db.query('select name from public.organizations where id=$1',[org])).rows[0].name,'Test organization');
 assert.equal((await db.query("select count(*)::int as n from public.audit_logs where action='organization_registered'")).rows[0].n,1);
 assert.equal((await db.query('select role from public.profiles where id=$1',[id(6)])).rows[0].role,'organization');
 assert.equal((await db.query('select count(*)::int as n from public.platform_admins')).rows[0].n,1);
 // Legacy email users can register only after a Google identity is linked.
 await db.query("insert into auth.identities values($1,'google')",[id(2)]);
 await as(2);await register('Linked organization');
 await db.exec('reset role');
 const listing=(await db.query("insert into public.opportunities(organization_id,title,category,district,town,description,tasks,venue,latitude,longitude,activity_date,start_time,capacity) values($1,'Test event',(select name from public.categories limit 1),'Colombo','Colombo','Test description','Test tasks','Public venue',6.9,79.9,current_date,'09:00',10) returning id",[org])).rows[0].id;
 await db.query('insert into public.saved_opportunities(user_id,opportunity_id) values($1,$2)',[id(7),listing]);
 await db.query('insert into public.inquiries(volunteer_id,opportunity_id) values($1,$2)',[id(8),listing]);
 for(const n of [7,8]){await as(n);await assert.rejects(register(),/existing volunteer activity/);}
 await db.exec('reset role');
 assert.equal((await db.query('select count(*)::int as n from public.saved_opportunities')).rows[0].n,1);
 assert.equal((await db.query('select count(*)::int as n from public.inquiries')).rows[0].n,1);
 await db.exec(read('006_google_organization.sql'));
 assert.equal((await db.query('select count(*)::int as n from public.organizations where owner_id=$1',[id(1)])).rows[0].n,1);
 }finally{await db.close()}
});
