// Preserve the download landing/manifest when rebuilding the admin web.
// APKs live in GitHub Releases: Firebase Spark does not allow hosting APKs.
'use strict';
const fs = require('node:fs/promises');
const path = require('node:path');
const crypto = require('node:crypto');
const { createReadStream } = require('node:fs');

function validateManifest(value) {
  if (!/^\d+\.\d+\.\d+$/.test(value.version) ||
      !Number.isSafeInteger(value.build) || value.build < 1 ||
      value.file !== `RotaLimpa-${value.version}-${value.build}.apk` ||
      !/^[a-f0-9]{64}$/.test(value.sha256) ||
      !Number.isSafeInteger(value.bytes) || value.bytes < 1 ||
      !/^v\d+\.\d+\.\d+$/.test(value.releaseTag) ||
      value.downloadUrl !== `https://github.com/DanielXADA/RotaLimpa/releases/download/${value.releaseTag}/${value.file}` ||
      value.releaseUrl !== `https://github.com/DanielXADA/RotaLimpa/releases/tag/${value.releaseTag}`) {
    throw new Error('Manifesto de download inválido. Nenhuma publicação preparada.');
  }
  return value;
}

async function verifyArtifact(file, manifest) {
  const stat = await fs.stat(file);
  if (!stat.isFile() || stat.size !== manifest.bytes) {
    throw new Error('Tamanho do APK diverge do manifesto.');
  }
  const hash = crypto.createHash('sha256');
  for await (const chunk of createReadStream(file)) hash.update(chunk);
  if (hash.digest('hex') !== manifest.sha256) {
    throw new Error('Integridade do APK diverge do manifesto.');
  }
}

async function prepare() {
  const root = path.resolve(__dirname, '..');
  const manifest = validateManifest(JSON.parse(
    await fs.readFile(path.join(root, 'web/app-download.json'), 'utf8')));
  const output = path.join(root, 'build/web');
  // A missing web build must not turn this into a download-only deployment.
  await Promise.all(['index.html', 'main.dart.js'].map(
    name => fs.access(path.join(output, name))));
  const directory = path.join(output, 'downloads');
  await fs.mkdir(directory, { recursive: true });
  const deliveries = process.env.ROTALIMPA_DELIVERIES ||
    path.resolve(root, '../../entregas/rotalimpa');
  const archive = path.join(deliveries,
    `RotaLimpa-${manifest.version}-${manifest.build}`, manifest.file);
  let exists = true;
  try { await fs.access(archive); }
  catch (error) {
    if (error.code !== 'ENOENT') throw error;
    exists = false;
  }
  if (exists) await verifyArtifact(archive, manifest);
  await fs.writeFile(path.join(directory, manifest.file.replace(/\.apk$/, '.sha256.txt')),
    `${manifest.sha256}  ${manifest.file}\n`, 'utf8');
  await fs.mkdir(path.join(output, 'baixar'), { recursive: true });
  await fs.copyFile(path.join(root, 'web/baixar/index.html'),
    path.join(output, 'baixar/index.html'));
  await fs.copyFile(path.join(root, 'web/app-download.json'),
    path.join(output, 'app-download.json'));
  console.log(`Página preparada para a versão ${manifest.version}; APK no GitHub Releases.`);
}

module.exports = { validateManifest, verifyArtifact };
if (require.main === module) prepare().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
