import 'admin_report_download.dart';

AdminReportDownload createReportDownload() => const _Download();

class _Download implements AdminReportDownload {
  const _Download();
  @override
  bool get supported => false;
  @override
  void saveCsv(String filename, String contents) =>
      throw UnsupportedError('Exportação disponível na plataforma web.');
}
