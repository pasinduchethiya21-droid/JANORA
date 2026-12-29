import {createClient} from '@supabase/supabase-js';
import {today,visibleListings} from './utils.js';
const url=import.meta.env.VITE_SUPABASE_URL?.trim(), key=import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY?.trim();
// Never configure a service_role / secret key in Vite. Legacy anon keys are allowed.
function publicKey(k){if(!k||k.includes('YOUR_')||k.startsWith('sb_secret_'))return false;if(k.startsWith('sb_publishable_'))return true;try{const p=k.split('.')[1].replace(/-/g,'+').replace(/_/g,'/');return JSON.parse(atob(p)).role==='anon'}catch{return false}}
export const configured=Boolean(url?.startsWith('https://')&&!url.includes('YOUR_')&&publicKey(key));
export const supabase=configured?createClient(url,key,{auth:{flowType:'pkce',persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}}):null;
export const unwrap=({data,error})=>{if(error)throw new Error(error.message);return data};
const must=()=>{if(!supabase)throw new Error('JANORA has not been connected to Supabase. Follow README.md.');return supabase};
export const rpc=async(name,args={})=>unwrap(await must().rpc(name,args));
export async function fetchRows(makeQuery,max=10000){let rows=[];for(let start=0;start<max;start+=500){const batch=unwrap(await makeQuery().range(start,Math.min(start+499,max-1)))||[];rows.push(...batch);if(batch.length<500)break}return rows}
async function photos(rows){const paths=[...new Set(rows.map(e=>e.photo_path).filter(Boolean))];if(!paths.length)return rows;const urls=new Map();for(let i=0;i<paths.length;i+=100){const {data}=await must().storage.from('opportunity-photos').createSignedUrls(paths.slice(i,i+100),900);for(const x of data||[])if(x.signedUrl&&!x.error)urls.set(x.path,x.signedUrl)}return rows.map(e=>({...e,photo_url:urls.get(e.photo_path)||''}))}
export async function getPublicData(){const s=must();const [orgs,items,external,community]=await Promise.all([
 fetchRows(()=>s.from('organizations').select('*').eq('status','verified').order('name').order('id')),
 fetchRows(()=>s.from('opportunities').select('*').eq('status','published').gte('activity_date',today()).or('closing_date.is.null,closing_date.gte.'+today()).order('activity_date').order('id')),
 fetchRows(()=>s.from('external_items').select('*').eq('status','approved').in('provider',['mankiwwa','cityvoice','sarvodaya','voicefoundation','vforce','localngo']).or('expires_at.is.null,expires_at.gt.'+new Date().toISOString()).order('last_seen',{ascending:false}).order('id'),1000),
 rpc('public_community_requests')
]);return {orgs,external,community,events:await photos(visibleListings(items,orgs))}}
export async function getAccount(user){const s=must();const profile=unwrap(await s.from('profiles').select('*').eq('id',user.id).single());const admin=Boolean(unwrap(await s.rpc('is_admin')));const role=admin?'admin':profile.role;
 const result={profile,role,ownOrg:null,mine:[],inquiries:[],saved:[],allOrgs:[],allEvents:[],reports:[],users:[],audit:[],externalQueue:[],feedRuns:[],myRequests:[],requestQueue:[]};
 if(profile.suspended)return result;
 result.myRequests=await fetchRows(()=>s.from('community_requests').select('*').eq('author_id',user.id).order('created_at',{ascending:false}).order('id'),500);
 if(role==='admin'){
  const [allOrgs,allEvents,reports,users,audit,externalQueue,feedRuns,requestQueue]=await Promise.all([
   fetchRows(()=>s.from('organizations').select('*').order('created_at',{ascending:false}).order('id')),
   fetchRows(()=>s.from('opportunities').select('*').order('created_at',{ascending:false}).order('id')),
   fetchRows(()=>s.from('reports').select('*').order('created_at',{ascending:false}).order('id')),
   fetchRows(()=>s.from('profiles').select('*').order('created_at',{ascending:false}).order('id')),
   fetchRows(()=>s.from('audit_logs').select('*').order('id',{ascending:false}),1000),
 fetchRows(()=>s.from('external_items').select('*').order('last_seen',{ascending:false}).order('id'),1000),
 fetchRows(()=>s.from('feed_runs').select('*').order('id',{ascending:false}),50),
 fetchRows(()=>s.from('community_requests').select('*').order('created_at',{ascending:false}).order('id'),1000)
  ]);Object.assign(result,{allOrgs,allEvents:await photos(allEvents),reports,users,audit,externalQueue,feedRuns,requestQueue});
 }else if(role==='organization'){
  result.ownOrg=unwrap(await s.from('organizations').select('*').eq('owner_id',user.id).single());
  const [mine,inquiries]=await Promise.all([fetchRows(()=>s.from('opportunities').select('*').eq('organization_id',result.ownOrg.id).order('created_at',{ascending:false}).order('id')),rpc('my_inquiries')]);
  Object.assign(result,{mine:await photos(mine),inquiries:inquiries||[]});
 }else{
  const [saved,inquiries]=await Promise.all([fetchRows(()=>s.from('saved_opportunities').select('opportunity_id').eq('user_id',user.id).order('created_at').order('opportunity_id')),rpc('my_inquiries')]);
  Object.assign(result,{saved:saved.map(x=>x.opportunity_id),inquiries:inquiries||[]});
 }
 return result;
}
export async function uploadPhoto(file,user){if(!file||!file.size)return null;const extensions={'image/jpeg':'jpg','image/png':'png','image/webp':'webp'};if(!extensions[file.type]||file.size>5242880)throw new Error('Choose a JPEG, PNG or WebP image up to 5 MB.');const path=user.id+'/'+crypto.randomUUID()+'.'+extensions[file.type];unwrap(await must().storage.from('opportunity-photos').upload(path,file,{upsert:false,contentType:file.type}));return path;}
export async function removeOrphanPhoto(path){if(path)await must().storage.from('opportunity-photos').remove([path]);}
export async function signup({email,password,display_name,role}){return unwrap(await must().auth.signUp({email,password,options:{data:{display_name,role},emailRedirectTo:window.location.origin+window.location.pathname}}))}
export async function signin({email,password}){return unwrap(await must().auth.signInWithPassword({email,password}))}
export async function sendReset(email){return unwrap(await must().auth.resetPasswordForEmail(email,{redirectTo:window.location.origin+window.location.pathname}))}
export async function updatePassword(password){return unwrap(await must().auth.updateUser({password}))}
export async function signout(){return unwrap(await must().auth.signOut())}

export async function syncFeeds(){return unwrap(await must().functions.invoke('sync-feeds',{body:{}}))}

// Google OAuth uses the existing Supabase PKCE client. Client secret stays in Supabase.
export async function signInGoogle(){return unwrap(await must().auth.signInWithOAuth({provider:'google',options:{redirectTo:window.location.origin+window.location.pathname}}))}
