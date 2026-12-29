const clean=(x,max)=>String(x??'').replace(/<[^>]*>/g,' ').replace(/\s+/g,' ').trim().slice(0,max);
const iso=x=>x&&!Number.isNaN(Date.parse(x))?new Date(x).toISOString():null;
const https=x=>{try{const u=new URL(x);return u.protocol==='https:'&&!u.username&&!u.password?u.href:null}catch{return null}};
export function normalize(provider,kind,x){
 const id=clean(x.id,300),title=clean(x.title,300),url=https(x.url);
 if(!id||!title||!url)return null;
 return {provider,provider_id:id,kind,title,summary:clean(x.summary,1500),source_url:url,district:clean(x.district,100),source_language:['en','si','ta'].includes(x.language)?x.language:'en',published_at:iso(x.published_at),expires_at:iso(x.expires_at),closed:x.closed===true};
}
export async function readJson(url,options={}){
 if(!https(url))throw Error('HTTPS source required');
 const res=await fetch(url,{...options,signal:AbortSignal.timeout(18000),redirect:'error'});
 if(!res.ok)throw Error('Provider HTTP '+res.status);
 const reader=res.body.getReader();let size=0;const chunks=[];
 try{for(;;){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>5_000_000)throw Error('Provider response too large');chunks.push(value)}}finally{await reader.cancel().catch(()=>{})}
 return JSON.parse(await new Blob(chunks).text());
}
const map=(provider,kind,items)=>items.slice(0,100).map(x=>normalize(provider,kind,x)).filter(Boolean);
const districts=new Set(['Ampara','Anuradhapura','Badulla','Batticaloa','Colombo','Galle','Gampaha','Hambantota','Jaffna','Kalutara','Kandy','Kegalle','Kilinochchi','Kurunegala','Mannar','Matale','Matara','Monaragala','Mullaitivu','Nuwara Eliya','Polonnaruwa','Puttalam','Ratnapura','Trincomalee','Vavuniya']);
export function localItems(provider,kind,items){
 return items.filter(x=>x&&x.country==='LKA'&&districts.has(x.district)&&x.public_reuse_allowed===true)
 .slice(0,100).map(x=>normalize(provider,kind,{...x,summary:kind==='community_issue'?'':x.summary})).filter(Boolean);
}
export function providers(env){
 const feeds=[];
 for(const [p,k] of [['mankiwwa','community_issue'],['cityvoice','community_issue'],['sarvodaya','volunteer'],['voicefoundation','volunteer'],['vforce','volunteer'],['localngo','volunteer']]){
  const u=env('JANORA_'+p.toUpperCase()+'_URL'),t=env('JANORA_'+p.toUpperCase()+'_TOKEN');
  if(u)feeds.push([p,async()=>{const r=await readJson(u,{headers:t?{Authorization:'Bearer '+t}:{}});if(!Array.isArray(r.items))throw Error('Partner feed must return items array');return localItems(p,k,r.items)}]);
 }
 return feeds;
}
