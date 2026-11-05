const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

function fixture(fail = false) {
  const links = [], blobs = [], revoked = [], timers = [], win = {};
  vm.runInNewContext(fs.readFileSync('web/admin-report-download.js', 'utf8'), {
    window: win,
    Blob: class { constructor(parts, options) { blobs.push({parts, options}); } },
    URL: { createObjectURL: () => 'blob:local', revokeObjectURL: u => revoked.push(u) },
    document: {
      createElement: () => ({click() { if (fail) throw Error('download blocked'); }, remove() {this.removed = true;}}),
      body: {appendChild: a => links.push(a)},
    },
    setTimeout: (fn, ms) => timers.push({fn, ms}),
  });
  return {win, links, blobs, revoked, timers};
}
test('CSV usa Blob local, preserva conteúdo e libera URL temporária', () => {
  const f = fixture();
  f.win.rotaLimpaDownloadCsv('rota-limpa-coletas-pagina-1.csv', '\uFEFF"São Brás"');
  assert.equal(f.links[0].href, 'blob:local');
  assert.equal(f.links[0].download, 'rota-limpa-coletas-pagina-1.csv');
  assert.equal(f.links[0].removed, true);
  assert.equal(f.blobs[0].parts[0], '\uFEFF"São Brás"');
  f.timers[0].fn(); assert.deepEqual(f.revoked, ['blob:local']);
});
test('falha no navegador também remove link e libera recurso', () => {
  const f = fixture(true);
  assert.throws(() => f.win.rotaLimpaDownloadCsv('rota-limpa-respostas-pagina-1.csv', 'csv'));
  assert.equal(f.links[0].removed, true);
  f.timers[0].fn(); assert.equal(f.revoked.length, 1);
});
test('nome inválido não cria download nem recurso', () => {
  const f = fixture();
  assert.throws(() => f.win.rotaLimpaDownloadCsv('../other.html', 'csv'));
  assert.equal(f.blobs.length, 0);
});
