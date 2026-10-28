import fs from 'node:fs';
const dir='docs/rotas/';
const data=JSON.parse(fs.readFileSync(dir+'belem-planejamento-com-saobras.geojson','utf8'));
const all=data.features.flatMap(f=>f.geometry.coordinates);
const xs=all.map(p=>p[0]),ys=all.map(p=>p[1]);
const minX=Math.min(...xs),maxX=Math.max(...xs),minY=Math.min(...ys),maxY=Math.max(...ys);
const project=p=>[40+(p[0]-minX)/(maxX-minX)*600,40+(maxY-p[1])/(maxY-minY)*650];
const escape=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('"','&quot;');
const colors=['#186a3b','#217844','#298651','#31965e','#3da36b','#49af78','#58ba87','#67c595','#e67e22','#7566b3'];
const lines=data.features.map((f,i)=>{
 const points=f.geometry.coordinates.map(p=>project(p).map(v=>v.toFixed(1)).join(',')).join(' ');
 const [x,y]=project(f.geometry.coordinates[0]);
 return `<polyline points="${points}" fill="none" stroke="${colors[i]}" stroke-width="5" ${i>=8?'stroke-dasharray="9 5"':''}><title>${escape(f.properties.rua)}</title></polyline><circle cx="${x}" cy="${y}" r="12" fill="${colors[i]}"/><text x="${x}" y="${y+4}" text-anchor="middle" fill="white" font-size="12">${i+1}</text>`;
}).join('');
const legend=data.features.map((f,i)=>`<li><span style="color:${colors[i]}">●</span> ${escape(f.properties.rua)}${i===8?' — deslocamento, aproximadamente 1,4 km':i===9?' — pontos atuais a revisar':''}</li>`).join('');
fs.writeFileSync(dir+'revisao-percurso-belem.html',`<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Revisão do percurso de Belém</title><style>body{font:17px system-ui;margin:24px;color:#18352b;background:#f6faf7}main{max-width:1050px;margin:auto}.grid{display:grid;grid-template-columns:minmax(300px,680px) 1fr;gap:24px}svg{width:100%;background:white;border:1px solid #ccd8d0;border-radius:12px}li{margin:10px 0}.notice{padding:16px;background:#fff0d8;border-radius:8px} @media(max-width:750px){.grid{grid-template-columns:1fr}}</style><main><h1>Percurso de referência — Belém</h1><p class="notice">Planejamento em revisão. Perfil da ligação: automóvel. Liberação para caminhão pendente. Sem alteração da escala real.</p><p>Referência Pedreira → Marco → Canudos: 4,1 km. Ligação até São Brás: 1,4 km. Os pontos atuais de São Brás estão em roxo e precisam de revisão.</p><div class="grid"><svg viewBox="0 0 680 740" role="img" aria-label="Traçado geográfico esquemático com dez trechos numerados">${lines}<text x="15" y="22" font-size="14">N ↑</text><text x="15" y="730" font-size="12">Esquema de coordenadas, sem mapa de fundo. Não usar para navegação.</text></svg><div><h2>Trechos</h2><ol>${legend}</ol></div></div><p>A entrada cadastrada de São Brás está aproximadamente 16 m afastada da via ajustada pelo roteador. Não foi criada uma ligação artificial entre esses pontos.</p><p>Dados: OpenStreetMap, consultados em 04/10/2026; ligação calculada pelo OSRM em routing.openstreetmap.de. © <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>.</p></main></html>`);
console.log('Desenho e legenda gerados sem dependências externas.');
