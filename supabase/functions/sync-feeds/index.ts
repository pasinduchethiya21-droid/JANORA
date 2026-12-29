import { createClient } from 'npm:@supabase/supabase-js@2';
import { providers } from './providers.mjs';
const env=(k:string)=>Deno.env.get(k)||'';
Deno.serve(async req=>{
 const origin=req.headers.get('origin')||'';
 const allowed=env('JANORA_ALLOWED_ORIGINS').split(',').map(x=>x.trim()).filter(Boolean);
 const cors={'Access-Control-Allow-Origin':allowed.includes(origin)?origin:'null','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS','Vary':'Origin'};
 const reply=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{...cors,'Content-Type':'application/json'}});
 if(req.method==='OPTIONS')return new Response(null,{status:204,headers:cors});
 if(req.method!=='POST')return reply({error:'Method not allowed'},405);
 if(origin&&!allowed.includes(origin))return reply({error:'Origin not allowed'},403);
 const url=env('SUPABASE_URL'),anon=env('SUPABASE_ANON_KEY'),secret=env('SUPABASE_SERVICE_ROLE_KEY');
 const token=req.headers.get('authorization')?.replace(/^Bearer /i,'')||'';
 if(!token)return reply({error:'Sign in required'},401);
 const caller=createClient(url,anon,{global:{headers:{Authorization:'Bearer '+token}},auth:{persistSession:false}});
 const {data:user,error}=await caller.auth.getUser(token);
 if(error||!user.user)return reply({error:'Invalid session'},401);
 const {data:admin,error:adminError}=await caller.rpc('is_admin');
 if(adminError||!admin)return reply({error:'Administrator required'},403);
 const db=createClient(url,secret,{auth:{persistSession:false}});
 const results=await Promise.all((providers(env) as [string, () => Promise<unknown[]>][]).map(async ([provider,load])=>{
  try{const items=await load();const {data,error}=await db.rpc('import_external_items',{p_items:items});if(error)throw Error('Database import failed');const result={provider,succeeded:true,item_count:data,message:''};await db.from('feed_runs').insert(result);return result}
  catch(e){const result={provider,succeeded:false,item_count:0,message:'Source unavailable or database import failed'};await db.from('feed_runs').insert(result);return result}
 }));
 return reply({results});
});
