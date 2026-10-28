import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {directedCandidates,checkTurn,nearestRoad,metres} from './lib/road_audit.mjs';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const dir=path.join(root,'docs/rotas');
const read=(dir,name)=>JSON.parse(fs.readFileSync(path.join(dir,name),'utf8').replace(/^\uFEFF/,''));
const osm=read(dir,'belem-vias-auditoria-2026-10-04.json'),base=read(dir,'belem-pedreira-marco-canudos.geojson');
const edges=[];
for(const f of base.features) {
 const coords=f.geometry.coordinates;
 for(let i=1;i<coords.length;i++) edges.push({ordem:f.properties.ordem,rua:f.properties.rua,segmento:i,candidates:directedCandidates(osm,coords[i-1],coords[i],f.properties.rua)});
}
const turns=[];
for(let i=1;i<edges.length;i++) {
 const a=edges[i-1],b=edges[i],outcomes=[];
 for(const from of a.candidates) for(const to of b.candidates) outcomes.push(checkTurn(from,to,osm.restrictions));
 const connected=outcomes.filter(o=>o.status!=='disconnected');
 let status='not_matched';
 if(connected.length) status=connected.every(o=>o.status==='no_conflict_in_supplied_data')?'no_conflict_in_supplied_data':connected.every(o=>o.status==='conflict')?'conflict':'review';
 turns.push({posicao:i,entrada:a.rua,saida:b.rua,entreTrechos:a.ordem!==b.ordem,status,relations:[...new Set(connected.flatMap(o=>[...o.relations,...(o.review??[])]))]});
}
const m=read(path.join(root,'docs/firebase'),'migracao-saobras-uid-2026-10-04.json');
const points=JSON.parse(m.percursos.sao_bras_v1.pontosJson).map(p=>[p.longitude,p.latitude]);
const adjustments=points.map((p,i)=>{
 const n=nearestRoad(osm,p);
 return {ponto:i+1,original:p,viaMaisProxima:n?.name,viaId:n?.way,afastamentoMetros:n?Math.round(n.distance*10)/10:null,projecaoIndicativa:n?.projected,validacao:'Projeção geométrica local; não aprova acesso nem altera cadastro'};
});
const straight=[];
for(let i=1;i<points.length;i++) {
 const a=points[i-1],b=points[i],steps=Math.max(1,Math.ceil(metres(a,b)/20)),samples=[];
 for(let j=0;j<=steps;j++) {
  const p=[a[0]+(b[0]-a[0])*j/steps,a[1]+(b[1]-a[1])*j/steps];
  const n=nearestRoad(osm,p); samples.push(n?.distance??Infinity);
 }
 straight.push({entrePontos:[i,i+1],distanciaRetaMetros:Math.round(metres(a,b)),maiorAfastamentoAmostradoMetros:Math.round(Math.max(...samples)*10)/10,amostrasAcima30m:samples.filter(d=>d>30).length,totalAmostras:samples.length});
}
const report={consultadoEm:osm.consultadoEm,metodo:'Comparação local sobre a cópia OSM; nenhum ponto enviado a serviço externo nesta etapa',aptoParaOperacao:false,transicoes:turns,resumo:{segmentos:edges.length,transicoes:turns.length,encontrosEntreTrechos:turns.filter(t=>t.entreTrechos).length,conflitos:turns.filter(t=>t.status==='conflict').length,pendencias:turns.filter(t=>!['conflict','no_conflict_in_supplied_data'].includes(t.status)).length},saoBras:{pontos:adjustments,segmentosRetos:straight,limites:'Via mais próxima não significa via correta. Amostragem não valida o caminho entre pontos, sentido ou conversões. Limite de 30 m é apenas referência da tolerância atual do aplicativo.'},consultaRoteador13Pontos:fs.existsSync(path.join(dir,'consulta-osrm-saobras-autorizada.json')) ? read(dir,'consulta-osrm-saobras-autorizada.json') : {executada:false,motivo:'Bloqueio da revisão automática por compartilhamento externo sem autorização específica'}};
fs.writeFileSync(path.join(dir,'resultado-conversoes-saobras-2026-10-04.json'),JSON.stringify(report,null,2));
const draft={type:'FeatureCollection',referencia:{uso:'Diagnóstico local; não aprovado para operação',publicadoNoFirebase:false},features:adjustments.map(p=>({type:'Feature',properties:{ponto:p.ponto,via:p.viaMaisProxima,afastamentoMetros:p.afastamentoMetros,validacao:'Ajuste indicativo, requer revisão'},geometry:{type:'LineString',coordinates:[p.original,p.projecaoIndicativa]}}))};
fs.writeFileSync(path.join(dir,'saobras-ajustes-indicativos.geojson'),JSON.stringify(draft,null,2));
console.log(JSON.stringify({resumo:report.resumo,pontos:adjustments.map(p=>({ponto:p.ponto,via:p.viaMaisProxima,metros:p.afastamentoMetros})),segmentos:straight},null,2));

