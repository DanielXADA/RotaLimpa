import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {metres,directionAllowed} from './lib/road_audit.mjs';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),dir=path.join(root,'docs/rotas');
const read=n=>JSON.parse(fs.readFileSync(path.join(dir,n),'utf8').replace(/^\uFEFF/,''));
const osm=read('belem-vias-auditoria-2026-10-04.json'),response=read('saobras-osrm-revisao-2026-10-04.json');
const coords=response.routes[0].geometry.coordinates;
function projection(p,a,b) {
 const k=111195,c=Math.cos(p[1]*Math.PI/180),ax=(a[0]-p[0])*k*c,ay=(a[1]-p[1])*k,bx=(b[0]-p[0])*k*c,by=(b[1]-p[1])*k;
 const dx=bx-ax,dy=by-ay,den=dx*dx+dy*dy;
 if(!den) return null;
 const t=-(ax*dx+ay*dy)/den;
 return {t,distance:Math.hypot(ax+t*dx,ay+t*dy)};
}
const edges=osm.ways.flatMap(w=>w.nodes.slice(1).map((n,i)=>({way:w,a:osm.nodes[w.nodes[i]],b:osm.nodes[n]}))).filter(e=>e.a&&e.b);
const segments=[];const used=new Set();
for(let i=1;i<coords.length;i++) {
 const a=coords[i-1],b=coords[i];
 if(metres(a,b)<.1) {segments.push({segmento:i,status:'duplicate',vias:[]});continue;}
 const hits=[];
 for(const edge of edges) {
  const p=projection(a,edge.a,edge.b),q=projection(b,edge.a,edge.b);
  if(p&&q&&p.distance<1.5&&q.distance<1.5&&p.t>=-.02&&p.t<=1.02&&q.t>=-.02&&q.t<=1.02) hits.push({id:edge.way.id,allowed:directionAllowed(edge.way.tags,q.t<p.t)});
 }
 const allowed=hits.filter(h=>h.allowed);
 allowed.forEach(h=>used.add(h.id));
 segments.push({segmento:i,status:allowed.length?'matched':hits.length?'direction_conflict':'not_matched',vias:[...new Set(allowed.map(h=>h.id))]});
}
const keys=['access','motor_vehicle','motorcar','hgv','hgv:conditional','access:conditional','service','width','maxwidth','maxheight','maxweight','maxweightrating','maxlength','lanes','surface','smoothness','oneway'];
const ways=osm.ways.filter(w=>used.has(w.id)).map(w=>({id:w.id,nome:w.tags.name??'Via sem nome',classe:w.tags.highway,dados:Object.fromEntries(keys.filter(k=>w.tags[k]!==undefined).map(k=>[k,w.tags[k]])),revisar:w.tags.highway==='service'||/^(Alameda|Passagem|Vila)\b/i.test(w.tags.name??'')||['private','no','destination','delivery','customers'].includes(w.tags.access)||['private','no'].includes(w.tags.hgv)}));
const legs=response.routes[0].legs.map((l,i)=>({de:i+1,para:i+2,metros:l.distance,vias:[...new Set(l.steps.filter(s=>s.distance>0).map(s=>s.name||'Via sem nome'))]}));
const report={data:'2026-10-04',operacional:false,fonte:'Resposta OSRM autorizada e cópia local OSM',metodo:'Correspondência geométrica de segmentos com tolerância 1,5 m; projeções nas extremidades permitem pontos ajustados no meio da via',segmentos:segments,resumo:{total:segments.length,identificados:segments.filter(s=>s.status==='matched').length,naoIdentificados:segments.filter(s=>s.status==='not_matched').length,conflitosSentido:segments.filter(s=>s.status==='direction_conflict').length,duplicados:segments.filter(s=>s.status==='duplicate').length,vias:ways.length,viasARevisar:ways.filter(w=>w.revisar).length},vias:ways,trechos:legs,limites:['Corresponder a uma via não libera acesso para caminhão','Ausência de largura ou limite de peso no OSM não comprova capacidade','Revisão em campo e medidas do caminhão permanecem pendentes','Pontos e geometria ativos não foram alterados']};
fs.writeFileSync(path.join(dir,'saobras-revisao-acessos.json'),JSON.stringify(report,null,2));
console.log(JSON.stringify({resumo:report.resumo,revisar:ways.filter(w=>w.revisar)},null,2));
