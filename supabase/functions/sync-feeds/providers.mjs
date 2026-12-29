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
export function providers(env){
 const feeds=[];
 if(env('RELIEFWEB_APPNAME'))feeds.push(['reliefweb',async()=>{const r=await readJson('https://api.reliefweb.int/v2/reports?appname='+encodeURIComponent(env('RELIEFWEB_APPNAME')),{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({filter:{field:'country.iso3',value:'LKA'},fields:{include:['title','url','date.created']},sort:['date.created:desc'],limit:50})});return map('reliefweb','humanitarian',r.data.map(x=>({id:x.id,title:x.fields.title,url:x.fields.url,published_at:x.fields.date?.created}))) }]);
 feeds.push(['hdx',async()=>{const r=await readJson('https://data.humdata.org/api/3/action/package_search?fq=groups%3Alka&rows=50');if(!r.success)throw Error('CKAN search failed');return map('hdx','dataset',r.result.results.map(x=>({id:x.id,title:x.title,url:'https://data.humdata.org/dataset/'+encodeURIComponent(x.name),published_at:x.metadata_modified}))) }]);
 if(env('JANORA_GOV_DATA_URL'))feeds.push(['gov',async()=>{const r=await readJson(env('JANORA_GOV_DATA_URL'));if(!r.success)throw Error('CKAN search failed');return map('gov','dataset',r.result.results.map(x=>({id:x.id,title:x.title,url:x.url||new URL('/dataset/'+encodeURIComponent(x.name),env('JANORA_GOV_DATA_URL')).href,published_at:x.metadata_modified}))) }]);
 if(env('JANORA_ENABLE_OSM')==='true')feeds.push(['osm',async()=>{const query='[out:json][timeout:15];area["ISO3166-1"="LK"][admin_level=2]->.a;nwr["amenity"~"^(community_centre|library)$"]["name"](area.a);out tags 50;';const r=await readJson('https://overpass-api.de/api/interpreter',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({data:query})});return map('osm','directory',r.elements.map(x=>({id:x.type+'/'+x.id,title:x.tags.name,url:'https://www.openstreetmap.org/'+x.type+'/'+x.id,summary:'© OpenStreetMap contributors'}))) }]);
 for(const [p,k] of [['idealist','volunteer'],['mankiwwa','community_issue'],['cityvoice','community_issue']]){const u=env('JANORA_'+p.toUpperCase()+'_URL'),t=env('JANORA_'+p.toUpperCase()+'_TOKEN');if(u)feeds.push([p,async()=>{const r=await readJson(u,{headers:t?{Authorization:'Bearer '+t}:{}});if(!Array.isArray(r.items))throw Error('Partner feed must return items array');return map(p,k,r.items.map(x=>({...x,summary:k==='community_issue'?'':x.summary,district:k==='community_issue'?'':x.district}))) }])}
 return feeds;
}
