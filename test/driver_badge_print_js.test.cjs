const {test}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
class Events {constructor(){this.events=new Map();}addEventListener(name,cb){this.events.set(name,cb);}removeEventListener(name,cb){if(this.events.get(name)===cb)this.events.delete(name);}emit(name){this.events.get(name)?.();}}
function fixture({throwPrint=false}={}){
 const win=new Events(),frames=[],timers=new Map();let seq=0;
 const document={createElement(name){assert.equal(name,'iframe');const f=new Events();f.style={};f.attrs={};f.setAttribute=(k,v)=>f.attrs[k]=v;f.remove=()=>f.removed=true;f.contentDocument={body:{replaceChildren(){f.cleared=true;}}};f.contentWindow=new Events();f.contentWindow.focus=()=>{};f.contentWindow.print=()=>{f.printCalls=(f.printCalls??0)+1;if(throwPrint)throw Error('unavailable');};return f;},body:{appendChild(f){frames.push(f);queueMicrotask(()=>f.emit('load'));}}};
 const context={window:win,document,Promise,Error,Object,setTimeout(fn,ms){const id=++seq;timers.set(id,{fn,ms});if(ms===0)queueMicrotask(()=>{if(timers.has(id)){timers.delete(id);fn();}});return id;},clearTimeout(id){timers.delete(id);}};
 vm.runInNewContext(fs.readFileSync('web/driver-badge-print.js','utf8'),context);
 return {win,frames,timers};
}
const tick=()=>new Promise(r=>setImmediate(r));
const html='<!doctype html><html><body>Fixture local sem conta real</body></html>';
test('imprime só o frame local e limpa o documento após imprimir ou cancelar',async()=>{const{win,frames}=fixture();const result=win.rotaLimpaPrintDriverBadge(html);await tick();const f=frames[0];assert.equal(f.srcdoc,html);assert.equal(f.printCalls,1);assert.equal(f.attrs.sandbox,'allow-same-origin allow-modals');f.contentWindow.emit('afterprint');assert.equal(await result,true);assert.equal(f.srcdoc,'');assert.equal(f.cleared,true);assert.equal(f.removed,true);});
test('não abre impressões concorrentes nem conserva bloqueio após concluir',async()=>{const{win,frames}=fixture();const first=win.rotaLimpaPrintDriverBadge(html);await assert.rejects(win.rotaLimpaPrintDriverBadge(html));await tick();assert.equal(frames.length,1);frames[0].contentWindow.emit('afterprint');await first;const second=win.rotaLimpaPrintDriverBadge(html);await tick();frames[1].contentWindow.emit('afterprint');await second;});
test('erro do navegador limpa o conteúdo sem deixar dados no frame',async()=>{const{win,frames}=fixture({throwPrint:true});await assert.rejects(win.rotaLimpaPrintDriverBadge(html));assert.equal(frames[0].removed,true);assert.equal(frames[0].srcdoc,'');});
test('tempo limite e saída da página removem a prévia confidencial',async()=>{for(const mode of ['timeout','pagehide']){const{win,frames,timers}=fixture();const job=win.rotaLimpaPrintDriverBadge(html);await tick();if(mode==='timeout')[...timers.values()].find(t=>t.ms===300000).fn();else win.emit('pagehide');await assert.rejects(job);assert.equal(frames[0].removed,true);assert.equal(frames[0].srcdoc,'');}});
