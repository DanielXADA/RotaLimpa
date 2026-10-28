/* Impressão local: sem rede, armazenamento, logs ou segredo em URL/título. */
(() => {
  let active = false;
  window.rotaLimpaPrintDriverBadge = (html) => new Promise((resolve, reject) => {
    if (active) { reject(new Error('Já existe uma impressão aberta.')); return; }
    if (typeof html !== 'string' || !html.startsWith('<!doctype html>')) { reject(new Error('Documento inválido.')); return; }
    active = true;
    const frame = document.createElement('iframe');
    frame.title = 'Impressão de crachá GPSColetaRT';
    frame.setAttribute('aria-hidden', 'true');
    frame.setAttribute('sandbox', 'allow-same-origin allow-modals');
    Object.assign(frame.style, {position:'fixed',left:'-10000px',top:'0',width:'800px',height:'1100px',border:'0'});
    let done = false, timer;
    const complete = (ok) => {
      if (done) return;
      done = true;
      clearTimeout(timer);
      window.removeEventListener('pagehide', abort);
      try { frame.contentDocument?.body?.replaceChildren(); frame.srcdoc = ''; } catch (_) { /* pode já estar fechado */ }
      frame.remove(); active = false;
      if (ok) resolve(true); else reject(new Error('Não foi possível abrir ou concluir o diálogo de impressão. Tente novamente.'));
    };
    const abort = () => complete(false);
    window.addEventListener('pagehide', abort, {once:true});
    timer = setTimeout(abort, 300000);
    frame.addEventListener('error', abort, {once:true});
    frame.addEventListener('load', () => {
      if (done) return;
      const target = frame.contentWindow;
      if (!target || typeof target.print !== 'function') { abort(); return; }
      target.addEventListener('afterprint', () => complete(true), {once:true});
      setTimeout(() => { if (!done) { try { target.focus(); target.print(); } catch (_) { abort(); } } }, 0);
    }, {once:true});
    try { frame.srcdoc = html; document.body.appendChild(frame); } catch (_) { abort(); }
  });
})();
