import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/admin_insights.dart';
import '../models/admin_operational_report.dart';

class OperationalReportRequest {
  const OperationalReportRequest({
    required this.kind,
    required this.from,
    required this.until,
    this.after,
  });
  final AdminReportKind kind;
  final DateTime from, until;
  final DocumentSnapshot<Map<String, dynamic>>? after;
}

class OperationalReportPage {
  const OperationalReportPage(this.rows, {this.next});
  final List<AdminRecord> rows;
  final DocumentSnapshot<Map<String, dynamic>>? next;
}

/// Read-only, bounded, server-confirmed. Existing administrative rules apply.
class AdminOperationalReportService {
  AdminOperationalReportService({FirebaseFirestore? firestore})
    : db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;
  static const pageSize = 30;

  Future<OperationalReportPage> load(OperationalReportRequest request) async {
    if (!request.from.isBefore(request.until) ||
        request.until.difference(request.from) > const Duration(days: 93)) {
      throw ArgumentError('Consulte um período de até 93 dias.');
    }
    Query<Map<String, dynamic>> query = db
        .collection(request.kind.collection)
        .where(
          request.kind.dateField,
          isGreaterThanOrEqualTo: Timestamp.fromDate(request.from),
        )
        .where(
          request.kind.dateField,
          isLessThan: Timestamp.fromDate(request.until),
        )
        .orderBy(request.kind.dateField, descending: true)
        .limit(pageSize + 1);
    if (request.after != null) query = query.startAfterDocument(request.after!);
    final snapshot = await query.get(const GetOptions(source: Source.server));
    final docs = snapshot.docs.take(pageSize).toList();
    return OperationalReportPage(
      docs.map((d) => AdminRecord(d.id, d.data())).toList(),
      next: snapshot.docs.length > pageSize ? docs.last : null,
    );
  }
}
