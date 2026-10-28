export function metres(a,b) {
 const rad=Math.PI/180,x=(b[0]-a[0])*rad*Math.cos((a[1]+b[1])/2*rad),y=(b[1]-a[1])*rad;
 return 6371000*Math.hypot(x,y);
}
export function directionAllowed(tags,reverse) {
 const one=tags.oneway;
 if(['yes','1','true'].includes(one)||(one===undefined&&tags.junction==='roundabout')) return !reverse;
 if(one==='-1') return reverse;
 return true;
}
export function directedCandidates(osm,a,b,name) {
 const candidates=[];
 for(const w of osm.ways.filter(w=>!name||w.tags.name===name)) {
  for(let i=1;i<w.nodes.length;i++) {
   const u=w.nodes[i-1],v=w.nodes[i],c=osm.nodes[u],d=osm.nodes[v];
   if(!c||!d) continue;
   if(metres(a,c)<1.5&&metres(b,d)<1.5&&directionAllowed(w.tags,false)) candidates.push({way:w.id,from:u,to:v});
   if(metres(a,d)<1.5&&metres(b,c)<1.5&&directionAllowed(w.tags,true)) candidates.push({way:w.id,from:v,to:u});
  }
 }
 return candidates;
}
export function checkTurn(from,to,relations) {
 if(from.to!==to.from) return {status:'disconnected',relations:[]};
 const violations=[],review=[];
 for(const r of relations) {
  const starts=r.members.filter(m=>m.role==='from'&&m.type==='way').map(m=>m.ref);
  if(!starts.includes(from.way)) continue;
  const via=r.members.filter(m=>m.role==='via');
  if(via.some(m=>m.type==='way')) {review.push(r.id);continue;}
  if(via.length!==1||via[0].type!=='node'||via[0].ref!==from.to) continue;
  const ends=r.members.filter(m=>m.role==='to'&&m.type==='way').map(m=>m.ref);
  const restriction=r.tags.restriction;
  if(r.tags.except||Object.keys(r.tags).some(k=>k.includes('conditional')||k.startsWith('restriction:'))) {review.push(r.id);continue;}
  if(restriction?.startsWith('no_')&&ends.includes(to.way)) {
   if(restriction==='no_u_turn'&&from.way===to.way&&from.from!==to.to) continue;
   violations.push(r.id);
  }
  if(restriction?.startsWith('only_')&&!ends.includes(to.way)) violations.push(r.id);
 }
 return {status:violations.length?'conflict':review.length?'review':'no_conflict_in_supplied_data',relations:violations,review};
}
export function nearestRoad(osm,p) {
 const motor=new Set(['motorway','trunk','primary','secondary','tertiary','unclassified','residential','living_street','service','motorway_link','trunk_link','primary_link','secondary_link','tertiary_link']);
 let best=null;
 const k=111195,c=Math.cos(p[1]*Math.PI/180);
 for(const way of osm.ways.filter(w=>motor.has(w.tags.highway))) {
  for(let i=1;i<way.nodes.length;i++) {
   const a=osm.nodes[way.nodes[i-1]],b=osm.nodes[way.nodes[i]];
   if(!a||!b) continue;
   const ax=(a[0]-p[0])*k*c,ay=(a[1]-p[1])*k,bx=(b[0]-p[0])*k*c,by=(b[1]-p[1])*k;
   const dx=bx-ax,dy=by-ay,den=dx*dx+dy*dy;
   const t=den?Math.max(0,Math.min(1,-(ax*dx+ay*dy)/den)):0;
   const distance=Math.hypot(ax+t*dx,ay+t*dy);
   if(!best||distance<best.distance) best={distance,way:way.id,name:way.tags.name??'Via sem nome',projected:[a[0]+t*(b[0]-a[0]),a[1]+t*(b[1]-a[1])],tags:way.tags};
  }
 }
 return best;
}
