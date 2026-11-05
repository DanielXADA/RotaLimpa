'use strict';
// Local file only: no upload, navigation, analytics or external endpoint.
window.rotaLimpaDownloadCsv = function (filename, contents) {
  if (!/^rota-limpa-[a-z0-9-]+\.csv$/.test(filename)) {
    throw new Error('Nome de arquivo inválido.');
  }
  const url = URL.createObjectURL(new Blob([contents], {type: 'text/csv;charset=utf-8'}));
  const link = document.createElement('a');
  try {
    link.href = url;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
  } finally {
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 60000);
  }
};
