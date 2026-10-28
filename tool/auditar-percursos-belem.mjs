import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const read=name=>JSON.parse(fs.readFileSync(path.join(root,'docs/rotas',name),'utf8').replace(/^\uFEFF/,''));
const base=read('belem-pedreira-marco-canudos.geojson');
const osm=read('belem-vias-auditoria-2026-10-04.json');
const routing=read('canudos-saobras-osrm-2026-10-04.json');
const migration=JSON.parse(fs.readFileSync(path.join(root,'docs/firebase/migracao-saobras-uid-2026-10-04.json'),'utf8').replace(/^\uFEFF/,''));
function metres(a,b) {
 const rad=Math.PI/180, x=(b[0]-a[0])*rad*Math.cos((a[1]+b[1])/2*rad),y=(b[1]-a[1])*rad;
 return 6371000*Math.hypot(x,y);
}
const audit=[]; const used=new Set();
for(const feature of base.features) {
 const coords=feature.geometry.coordinates, issues=[];
 let checked=0, distance=0;
 for(let i=1;i<coords.length;i++) {
  const a=coords[i-1],b=coords[i]; distance+=metres(a,b);
  const hits=[];
  for(const way of osm.ways.filter(w=>w.tags.name===feature.properties.rua)) {
   for(let j=1;j<way.nodes.length;j++) {
    const c=osm.nodes[way.nodes[j-1]],d=osm.nodes[way.nodes[j]];
    if(!c||!d) continue;
    if(metres(a,c)<1.5&&metres(b,d)<1.5) hits.push({way,reverse:false});
    if(metres(a,d)<1.5&&metres(b,c)<1.5) hits.push({way,reverse:true});
   }
  }
  const allowed=hits.filter(({way,reverse})=>{
    const one=way.tags.oneway;
    if(['yes','1','true'].includes(one)||(one===undefined&&way.tags.junction==='roundabout')) return !reverse;
    if(one==='-1') return reverse;
    return true;
  });
  if(!hits.length) issues.push({segmento:i,tipo:'Segmento não encontrado no cadastro atual'});
  else if(!allowed.length) issues.push({segmento:i,tipo:'Sentido contrário ao oneway cadastrado',vias:hits.map(h=>h.way.id)});
  else {checked++;allowed.forEach(h=>used.add(h.way.id));}
 }
 audit.push({ordem:feature.properties.ordem,rua:feature.properties.rua,segmentos:coords.length-1,segmentosComSentidoCompativel:checked,distanciaMetros:Math.round(distance),problemas:issues});
}
const gaps=base.features.slice(1).map((f,i)=>({entre:[i+1,i+2],metros:metres(base.features[i].geometry.coordinates.at(-1),f.geometry.coordinates[0])}));
const connector=routing.routes[0];
if(routing.code!=='Ok'||!connector?.geometry?.coordinates?.length) throw Error('Resposta de ligação inválida');
const start=base.features.at(-1).geometry.coordinates.at(-1);
const destination=JSON.parse(migration.percursos.sao_bras_v1.pontosJson)[0];
const requested=[destination.longitude,destination.latitude];
const relevantRestrictions=osm.restrictions.filter(r=>r.members.some(m=>m.type==='way'&&used.has(m.ref)));
const tags=['hgv','hgv:conditional','access','access:conditional','motor_vehicle','maxweight','maxweightrating','maxheight','maxwidth','maxlength','oneway'];
const roads=osm.ways.filter(w=>used.has(w.id)||connector.legs[0].steps.some(s=>s.name===w.tags.name)).map(w=>({id:w.id,rua:w.tags.name,restricoes:Object.fromEntries(tags.filter(k=>w.tags[k]!==undefined).map(k=>[k,w.tags[k]]))}));
const report={consultadoEm:osm.consultadoEm,perfilLigacao:'automóvel',aptoParaOperacao:false,trechos:audit,continuidade:gaps,distanciaBaseMetros:audit.reduce((s,a)=>s+a.distanciaMetros,0),ligacao:{distanciaMetros:connector.distance,tempoMotorSegundos:connector.duration,tempoColetaValidado:false,ajusteSaidaMetros:metres(start,connector.geometry.coordinates[0]),ajusteEntradaSaoBrasMetros:metres(requested,connector.geometry.coordinates.at(-1)),ruas:connector.legs[0].steps.filter(s=>s.distance>0).map(s=>({rua:s.name,distanciaMetros:s.distance}))},vias:roads,restricoesConversaoParaRevisao:relevantRestrictions,pendencias:['Medidas e peso máximo do Caminhão 05','Conferir restrições de conversão e exceções para coleta','Conferir sinalização e obras em campo','Confirmar entrada de São Brás: ponto cadastrado afastado da via','Referência não comprova cobertura integral dos bairros','Confirmar divisão dos trechos por bairro e pontos de coleta']};
fs.writeFileSync(path.join(root,'docs/rotas/resultado-auditoria-2026-10-04.json'),JSON.stringify(report,null,2));
const combined={type:'FeatureCollection',referencia:{uso:'Planejamento; não aprovado para coleta',publicadoNoFirebase:false,perfilLigacao:'automóvel',ajusteEntradaSaoBrasMetros:report.ligacao.ajusteEntradaSaoBrasMetros},features:[...base.features,{type:'Feature',properties:{ordem:9,tipo:'deslocamento',coleta:false,rua:'Ligação Canudos → São Brás',distanciaMetros:connector.distance,validacao:'Pendente para caminhão'},geometry:connector.geometry},{type:'Feature',properties:{ordem:10,tipo:'referencia_atual',rua:'São Brás: pontos atuais',validacao:'Geometria de teste; pontos esparsos'},geometry:{type:'LineString',coordinates:JSON.parse(migration.percursos.sao_bras_v1.pontosJson).map(p=>[p.longitude,p.latitude])}}]};
fs.writeFileSync(path.join(root,'docs/rotas/belem-planejamento-com-saobras.geojson'),JSON.stringify(combined,null,2));
console.log(JSON.stringify({trechos:audit.map(a=>({rua:a.rua,checados:a.segmentosComSentidoCompativel,total:a.segmentos,problemas:a.problemas})),continuidade:gaps,ligacao:report.ligacao,conversoes:relevantRestrictions.length},null,2));
