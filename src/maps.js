// Public venue and district-only map helpers. No browser geolocation.
import {districts,esc,mapUrl,directions} from './utils.js';

export function validCoordinates(location){
 if(!location||location.latitude==null||location.longitude==null||String(location.latitude).trim()===''||String(location.longitude).trim()==='')return null;
 const lat=Number(location.latitude),lng=Number(location.longitude);
 return Number.isFinite(lat)&&Number.isFinite(lng)&&lat>=5.8&&lat<=10&&lng>=79.5&&lng<=82?{latitude:lat,longitude:lng}:null;
}
export function googleSearch(query){
 if(typeof query!=='string'||!query.trim())return '';
 return 'https://www.google.com/maps/search/?api=1&query='+encodeURIComponent(query.trim());
}
export function districtQuery(district){return districts.includes(district)?district+' District, Sri Lanka':''}
export function venueQuery(location){const coords=validCoordinates(location);return coords?coords.latitude+','+coords.longitude:''}
export function googleEmbed(query,key,area=false){
 if(!query||typeof key!=='string'||!/^AIza[\w-]{30,60}$/.test(key.trim()))return '';
 return 'https://www.google.com/maps/embed/v1/place?'+new URLSearchParams({key:key.trim(),q:query,zoom:area?'10':'15'});
}
// Coarse regional viewports, not individual/organization coordinates or exact boundaries.
// District-only fallback map: no markers and a wide viewport.
const centers={Ampara:[7.1,81.7],Anuradhapura:[8.3,80.5],Badulla:[7.1,81.1],Batticaloa:[7.7,81.6],Colombo:[6.9,80.0],Galle:[6.2,80.2],Gampaha:[7.1,80.0],Hambantota:[6.3,81.1],Jaffna:[9.7,80.1],Kalutara:[6.6,80.1],Kandy:[7.3,80.7],Kegalle:[7.2,80.4],Kilinochchi:[9.4,80.4],Kurunegala:[7.6,80.2],Mannar:[8.9,80.0],Matale:[7.6,80.7],Matara:[6.1,80.5],Monaragala:[6.8,81.3],Mullaitivu:[9.2,80.5],'Nuwara Eliya':[6.9,80.7],Polonnaruwa:[8.0,81.0],Puttalam:[8.0,79.9],Ratnapura:[6.6,80.6],Trincomalee:[8.5,81.1],Vavuniya:[8.8,80.5]};
export function districtOverview(district){
 if(!districts.includes(district))return '';
 const [lat,lng]=centers[district],r=.39;
 return 'https://www.openstreetmap.org/export/embed.html?bbox='+encodeURIComponent([lng-r,lat-r,lng+r,lat+r].join(','))+'&layer=mapnik';
}
export const mapsKey=()=>import.meta.env?.VITE_GOOGLE_MAPS_EMBED_KEY||'';
const link=(href,label,cls='btn outline small')=>href?'<a class="'+cls+'" href="'+esc(href)+'" target="_blank" rel="noopener noreferrer">'+esc(label)+'</a>':'';
export function venueLinks(location){const query=venueQuery(location);return query?'<div class="action-row map-links">'+link(googleSearch(query),'Open Google Maps')+link(directions(location),'Directions')+'</div>':''}
export function mapPanel(location,{area=false,large=false,key=mapsKey()}={}){
 const query=area?districtQuery(location?.district):venueQuery(location);
 if(!query)return '<p class="notice">Map location unavailable. Check the published address or district.</p>';
 const google=googleEmbed(query,key,area),fallback=area?districtOverview(location.district):mapUrl(location);
 const title=area?'District overview':'Approved public venue';
 // Google maps embedded only when configured. The keyless OSM preview is always accessible.
 const osm='<iframe class="'+(large?'map-frame':'detail-map')+'" title="'+title+' — OpenStreetMap" src="'+esc(fallback)+'" loading="lazy" referrerpolicy="no-referrer" allowfullscreen></iframe><p class="helper map-credit">© OpenStreetMap contributors</p>';
 const gmap=google?'<iframe class="'+(large?'map-frame':'detail-map')+'" title="'+title+' — Google Maps" src="'+esc(google)+'" loading="lazy" referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe><details class="map-fallback"><summary>Use OpenStreetMap instead</summary>'+osm+'</details>':osm;
 return '<section class="location-panel"><div class="location-header"><div><span class="location-chip">'+(area?'Approximate area':'Public meeting location')+'</span><h3>'+esc(area?location.district+' District':title)+'</h3></div></div><p class="helper">'+(area?'The map shows the district only, not the requester’s address or exact location.':'Confirm the approved public meeting venue with the organization before travelling.')+'</p>'+gmap+'<div class="action-row map-links">'+link(googleSearch(query),'Open Google Maps')+(!area?link(directions(location),'Directions'):'')+'</div></section>';
}
export function districtMapButton(district){return districtQuery(district)?'<button class="btn outline small" type="button" data-action="district-map" data-id="'+esc(district)+'">View district map</button>':''}
export function parseCoordinates(input){
 const m=String(input||'').trim().match(/^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/);
 return m?validCoordinates({latitude:m[1],longitude:m[2]}):null;
}
// This is a manual coordinate picker; only public approved venues are accepted.
export function locationPicker(){
 return '<div class="full location-picker" data-map-picker><h3>Choose a public map location</h3><p class="helper">Search for an approved public venue in Google Maps. Copy its latitude and longitude, paste them below, then preview and save the form. Never enter a private home or sensitive institution location.</p><div class="action-row"><button class="btn outline small" type="button" data-map-control="search">Search venue in Google Maps</button></div><div class="picker-coordinates"><div class="field"><label>Latitude, longitude</label><input data-map-coords aria-label="Latitude, longitude" maxlength="60" placeholder="7.2, 79.8" autocomplete="off"></div><button class="btn outline" type="button" data-map-control="apply">Use coordinates</button><button class="btn outline" type="button" data-map-control="preview">Preview location</button></div><div data-map-message class="helper" role="status"></div><div data-map-preview></div></div>';
}
export function bindMapControls(translate,toast){
 document.addEventListener('click',ev=>{
 const button=ev.target.closest('[data-map-control]');if(!button)return;
 const picker=button.closest('[data-map-picker]'),form=picker?.closest('form');if(!form)return;
 const lat=form.elements.namedItem('latitude'),lng=form.elements.namedItem('longitude');
 const msg=picker.querySelector('[data-map-message]'),preview=picker.querySelector('[data-map-preview]');
 const report=text=>{msg.textContent=text;translate(msg)};
 const action=button.dataset.mapControl;
 if(action==='search'){
  const address=form.elements.namedItem('address')?.value||form.elements.namedItem('venue')?.value||'';
  const town=form.elements.namedItem('town')?.value||'',district=form.elements.namedItem('district')?.value||'';
  const query=[address.trim(),town.trim(),districtQuery(district)||'Sri Lanka'].filter(Boolean).join(', ');
  window.open(googleSearch(query),'_blank','noopener,noreferrer');return;
 }
 if(action==='apply'){
  const coords=parseCoordinates(picker.querySelector('[data-map-coords]').value);
  if(!coords){report('Enter valid Sri Lankan latitude and longitude separated by a comma.');return}
  lat.value=coords.latitude;lng.value=coords.longitude;preview.innerHTML='';report('Coordinates updated. Save the form to keep this location.');return;
 }
 const coords=validCoordinates({latitude:lat?.value,longitude:lng?.value});
 if(!coords){report('Enter valid Sri Lankan latitude and longitude separated by a comma.');return}
 msg.textContent='';preview.innerHTML=mapPanel(coords);translate(preview);
 });
}
