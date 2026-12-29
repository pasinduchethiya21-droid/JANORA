import test from 'node:test';
import assert from 'node:assert/strict';
import {esc,safeUrl,filterOpportunities,visibleListings,mapUrl,today,directions} from '../src/utils.js';
test('escape untrusted content and block unsafe URLs',()=>{
 assert.equal(esc('<img src=x onerror="x">'),'&lt;img src=x onerror=&quot;x&quot;&gt;');
 assert.equal(safeUrl('javascript:alert(1)'),'');
 assert.equal(safeUrl('data:text/html,foo'),'');
 assert.equal(safeUrl('https://example.org'),'https://example.org/');
});
test('published, verified, not expired only',()=>{
 const orgs=[{id:'a',status:'verified'},{id:'b',status:'pending'}], base={status:'published',activity_date:'2099-01-02',organization_id:'a'};
 assert.deepEqual(visibleListings([{...base,id:1},{...base,id:2,status:'draft'},{...base,id:3,organization_id:'b'},{...base,id:4,activity_date:'2000-01-01'},{...base,id:5,closing_date:'2000-01-01'}],orgs,today()).map(x=>x.id),[1]);
});
test('keyword, district, category, date, organization type and sorting',()=>{
 const orgs=[{id:'a',name:'Teaching group',type:'Education institution'}],items=[{id:1,title:'Reading circle',description:'Community learning',organization_id:'a',district:'Colombo',category:'Education',activity_date:'2099-02-01',created_at:'2098-01-01'},{id:2,title:'Tree planting',organization_id:'b',district:'Gampaha',category:'Environment',activity_date:'2099-01-01',created_at:'2098-02-01'}];
 assert.equal(filterOpportunities(items,{keyword:'teaching',district:'Colombo',category:'Education',date:'2099-01-01',orgType:'Education institution'},orgs)[0].id,1);
 assert.equal(filterOpportunities(items,{org:'b'},orgs)[0].id,2);
 assert.equal(filterOpportunities(items,{sort:'newest'},orgs)[0].id,2);
 assert.equal(filterOpportunities(items,{keyword:'missing'},orgs).length,0);
});
test('maps validate bounds and avoid unsafe strings',()=>{
 assert.match(mapUrl({latitude:7.2,longitude:79.8}),/^https:\/\/www\.openstreetmap\.org/);
 assert.match(directions({latitude:7.2,longitude:79.8}),/^https:\/\/www\.google\.com\/maps\/dir/);
 assert.equal(mapUrl({latitude:'bad',longitude:79.8}),'');
 assert.equal(directions({latitude:0,longitude:0}),'');
});
