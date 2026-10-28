import fs from 'node:fs';
import {metres,directionAllowed,checkTurn} from './lib/road_audit.mjs';
const dir='docs/rotas/';
const osm=JSON.parse(fs.readFileSync(dir+'belem-vias-auditoria-2026-10-04.json','utf8'));
const names=new Set(['Avenida José Bonifácio','Avenida Gentil Bittencourt','Avenida Conselheiro Furtado','Travessa Barão de Mamoré']);
const ways=osm.ways.filter(w=>names.has(w.tags.name)&&['primary','secondary','tertiary','residential'].includes(w.tags.highway)&&!['private','no','destination','delivery','customers'].includes(w.tags.access)&&!['private','no'].includes(w.tags.motor_vehicle)&&!['private','no'].includes(w.tags.hgv)&&!Object.keys(w.tags).some(k=>k.includes('conditional')));
const graph=new Map();
for(const way of ways) for(let i=1;i<way.nodes.length;i++) {
 const a=way.nodes[i-1],b=way.nodes[i];if(!osm.nodes[a]||!osm.nodes[b])continue;
 const add=(from,to)=>{const edge={from,to,way:way.id,name:way.tags.name,distance:metres(osm.nodes[from],osm.nodes[to])};if(!graph.has(from))graph.set(from,[]);graph.get(from).push(edge);};
 if(directionAllowed(way.tags,false))add(a,b);if(directionAllowed(way.tags,true))add(b,a);
}
function search(start,end,previous) {
 const key=e=>`${e.to}|${e.way}|${e.from}`;
 const initial=previous??{from:'',to:start,way:''};const initialKey=key(initial);
 const queue=[{edge:initial,cost:0,key:initialKey}],best=new Map([[initialKey,0]]),parents=new Map();
 while(queue.length) {
  queue.sort((a,b)=>a.cost-b.cost);const current=queue.shift();if(current.cost!==best.get(current.key))continue;
  if(current.edge.to===end&&current.key!==initialKey) {
   const result=[];let k=current.key;while(k!==initialKey){const p=parents.get(k);result.push(p.edge);k=p.previous;}return result.reverse();
  }
  for(const next of graph.get(current.edge.to)??[]) {
   if(current.edge.way&&checkTurn(current.edge,next,osm.restrictions).status!=='no_conflict_in_supplied_data')continue;
   if(current.edge.from===next.to)continue;
   const k=key(next),cost=current.cost+next.distance;
   if(cost<(best.get(k)??Infinity)){best.set(k,cost);parents.set(k,{previous:current.key,edge:next});queue.push({edge:next,cost,key:k});}
  }
 }
 return null;
}
const plans=[['6950883265','370205945','491630314','344718765','6950883265'],['6950883265','344718765','491630314','370205945','6950883265']];
let result;
for(const anchors of plans){let previous=null,edges=[],valid=true;for(let i=1;i<anchors.length;i++){const leg=search(anchors[i-1],anchors[i],previous);if(!leg){valid=false;break;}edges.push(...leg);previous=leg.at(-1);}if(valid&&(!result||edges.reduce((s,e)=>s+e.distance,0)<result.edges.reduce((s,e)=>s+e.distance,0))){result={anchors,edges};}}
if(!result)throw Error('Sem circuito dirigido nas vias selecionadas');
const coords=[osm.nodes[result.edges[0].from],...result.edges.map(e=>osm.nodes[e.to])];
const distance=result.edges.reduce((s,e)=>s+e.distance,0);
const streetSequence=[];for(const e of result.edges){if(streetSequence.at(-1)!==e.name)streetSequence.push(e.name);}
const lastTurn=checkTurn(result.edges.at(-1),result.edges[0],osm.restrictions);
if(lastTurn.status!=='no_conflict_in_supplied_data')throw Error('Fechamento do circuito precisa de revisão');
const report={id:'saobras_circuito_teste_v1',uso:'Simulação local, não operacional',data:'2026-10-04',publicadoNoFirebase:false,distanciaMetros:Math.round(distance),pontos:coords.length,sequenciaVias:streetSequence,anchors:result.anchors,edges:result.edges,coordinates:coords,validacao:{sentidosCompativeis:true,conversoesSemConflitoNaCopiaOSM:true,acessosPrivadosIdentificados:0,simulacaoAparelho:'Pendente',caminhao:'Pendente: medidas e conferência em campo'},limites:['Circuito de teste; não comprova cobertura integral de São Brás','Dados OSM sem confirmação de sinalização e obras atuais','Sem persistência de coleta ou transmissão de localização na simulação']};
fs.writeFileSync(dir+'saobras-circuito-teste-v1.json',JSON.stringify(report,null,2));
fs.writeFileSync(dir+'saobras-circuito-teste-v1.geojson',JSON.stringify({type:'FeatureCollection',referencia:{uso:report.uso,publicadoNoFirebase:false},features:[{type:'Feature',properties:{id:report.id,distanciaMetros:report.distanciaMetros,tipo:'circuito_teste'},geometry:{type:'LineString',coordinates:coords}}]},null,2));
fs.writeFileSync('lib/models/saobras_test_route_data.dart',`// Gerado por tool/criar-circuito-teste-saobras.mjs. Somente simulação local.\nconst saobrasTestCoordinates = <List<double>>[\n${coords.map(p=>`  [${p[1]}, ${p[0]}],`).join('\n')}\n];\n`);
console.log(JSON.stringify({distanciaMetros:report.distanciaMetros,pontos:coords.length,sequencia:streetSequence},null,2));


