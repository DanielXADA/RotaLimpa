import 'dart:js_interop';
import 'admin_report_download.dart';

@JS('rotaLimpaDownloadCsv')
external void _download(JSString filename, JSString contents);
AdminReportDownload createReportDownload() => const _Download();

class _Download implements AdminReportDownload {
  const _Download();
  @override
  bool get supported => true;
  @override
  void saveCsv(String filename, String contents) =>
      _download(filename.toJS, contents.toJS);
}
