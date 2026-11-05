'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const { validateManifest, verifyArtifact } = require('../scripts/prepare_app_download.cjs');

test('release manifest rejects path traversal and invalid hashes', () => {
  const manifest = require('../web/app-download.json');
  assert.equal(validateManifest(manifest), manifest);
  assert.throws(() => validateManifest({ ...manifest, file: '../../other.apk' }));
  assert.throws(() => validateManifest({ ...manifest, sha256: 'invalid' }));
  assert.throws(() => validateManifest({ ...manifest, bytes: -1 }));
  assert.throws(() => validateManifest({ ...manifest, downloadUrl: 'https://other.example/app.apk' }));
});

test('download preparation refuses a modified or truncated artifact', async () => {
  const directory = await fs.mkdtemp(path.join(os.tmpdir(), 'rota-download-'));
  try {
    const file = path.join(directory, 'artifact.apk');
    const data = Buffer.from('controlled artifact');
    const manifest = { bytes: data.length,
      sha256: crypto.createHash('sha256').update(data).digest('hex') };
    await fs.writeFile(file, data);
    await verifyArtifact(file, manifest);
    await fs.writeFile(file, Buffer.alloc(data.length, 1));
    await assert.rejects(verifyArtifact(file, manifest), /Integridade/);
    await fs.writeFile(file, data.subarray(1));
    await assert.rejects(verifyArtifact(file, manifest), /Tamanho/);
  } finally {
    await fs.rm(path.join(directory, 'artifact.apk'), { force: true });
    await fs.rmdir(directory);
  }
});
