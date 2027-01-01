import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
const source=readFileSync(new URL('../src/app.js',import.meta.url),'utf8');
const start=source.indexOf("document.addEventListener('submit',ev=>");
const end=source.indexOf("\nconst drawer=",start);
const submitSource=source.slice(start,end);
function harness(){
 const calls=[],notices=[],closed=[],refreshed=[],routes=[],storage=new Map();
 let handler;
 const ctx={document:{addEventListener:(_,fn)=>handler=fn},
  FormData:class{constructor(form){this.values=form.values}*[Symbol.iterator](){yield* Object.entries(this.values)}},
  perform:async(button,fn)=>fn(),
  rpc:async(name,args)=>calls.push({name,args:JSON.parse(JSON.stringify(args))}),
  sessionStorage:{setItem:(k,v)=>storage.set(k,v),removeItem:k=>storage.delete(k)},signInGoogle:async()=>calls.push({name:'google'}),route:r=>routes.push(r),tab:'overview',tabTrail:[],closeModal:()=>closed.push(true),refresh:async()=>refreshed.push(true),toast:msg=>notices.push(msg)
 };
 vm.runInNewContext(submitSource,ctx);
 async function fire(formId,values,status){
  // HTMLFormElement's named property `id` shadows its actual DOM id when a
  // field is named "id". Reproduce this exact condition from the browser.
  const form={id:values.id?{value:values.id}:formId,values,getAttribute:key=>key==='id'?formId:null,querySelector:()=>null};
  let prevented=false;
  await handler({target:form,preventDefault:()=>{prevented=true},submitter:{value:status}});
  return prevented;
 }
 return {fire,calls,notices,closed,refreshed,routes,storage,ctx};
}
test('community review catches the submit and sends the original hidden record ID and chosen status',async()=>{
 for(const status of ['approved','rejected','resolved']){
  const h=harness();
  assert(await h.fire('community-review-form',{id:'test-request',confirm:'on'},status));
  assert.deepEqual(h.calls,[{name:'review_community_request',args:{p_id:'test-request',p_status:status,p_confirm:true}}]);
  assert.equal(h.closed.length,1);assert.equal(h.refreshed.length,1);
  assert.deepEqual(h.notices,['Change saved.']);
 }
});
test('unchecked moderation confirmation remains false for backend enforcement',async()=>{
 const h=harness();assert(await h.fire('community-review-form',{id:'test-request'},'approved'));
 assert.equal(h.calls[0].args.p_confirm,false);
});
test('hidden ID fields no longer bypass external-feed, interest and report handling',async()=>{
 const cases=[
 ['feed-form',{id:'feed-record',confirm:'on',title_en:'Translation'},'approved','review_local_external_item'],
 ['interest-form',{id:'listing-id',message:'Interested'},'','create_inquiry'],
 ['report-form',{id:'listing-id',reason:'Privacy or safety concern',note:'Review'},'','create_report']
 ];
 for(const [form,values,status,expected] of cases){
  const h=harness();assert(await h.fire(form,values,status));assert.equal(h.calls[0].name,expected);assert.equal(h.calls[0].args.p_id,values.id);
 }
});
test('modal forms use dialog fallback, never default browser GET submissions',()=>{
 for(const id of ['google-auth-form','google-organization-form','listing-form','interest-form','report-form','community-form','community-review-form','feed-form'])
  assert(source.includes('<form id="'+id+'" method="dialog"'));
 assert(!submitSource.includes('f.id'));
});

test('Google-only login and registration preserve explicit account type intent',async()=>{
 for(const [type,intent] of [[undefined,'1'],['volunteer','1'],['organization','organization']]){
 const h=harness();assert(await h.fire('google-auth-form',{confirm:'on',account_type:type},''));
 assert.equal(h.storage.get('janora-google-flow'),intent);
 assert.deepEqual(h.calls,[{name:'google'}]);
 }
 const h=harness();await assert.rejects(h.fire('google-auth-form',{},''),/accept the privacy/);
 assert.equal(h.calls.length,0);
});
test('organization onboarding uses server RPC and opens profile for verification',async()=>{
 const h=harness();assert(await h.fire('google-organization-form',{name:'Demo organization',confirm:'on'},''));
 assert.deepEqual(h.calls,[{name:'register_google_organization',args:{p_name:'Demo organization',p_confirm:true}}]);
 assert.equal(h.ctx.tab,'profile');assert.deepEqual(h.routes,['dashboard']);assert.equal(h.refreshed.length,1);
});
test('no email or password authentication UI or API methods remain',()=>{
 const api=readFileSync(new URL('../src/api.js',import.meta.url),'utf8');
 assert(!source.includes('name="password"'));assert(!source.includes('name="email" type="email" autocomplete="email"'));
 assert(!api.includes('signInWithPassword'));assert(!api.includes('auth.signUp'));assert(!api.includes('resetPasswordForEmail'));
});
