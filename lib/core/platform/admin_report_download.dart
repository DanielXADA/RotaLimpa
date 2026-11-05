import 'admin_report_download_stub.dart'
    if (dart.library.js_interop) 'admin_report_download_web.dart';

abstract interface class AdminReportDownload {
  bool get supported;
  void saveCsv(String filename, String contents);
}

AdminReportDownload createAdminReportDownload() => createReportDownload();
