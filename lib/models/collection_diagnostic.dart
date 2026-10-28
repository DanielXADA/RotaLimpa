import '../features/citizen/data/collection_execution_event.dart';
import '../features/citizen/data/operational_collection_link.dart';
import '../features/citizen/data/public_collection_sample.dart';
import '../features/tracking/domain/models/telemetry_point.dart';

enum DiagnosticStatus { ok, blocked, waiting }

class DiagnosticCheck {
  const DiagnosticCheck(this.title, this.status, this.detail);
  final String title, detail;
  final DiagnosticStatus status;
}

class CollectionDiagnostic {
  const CollectionDiagnostic(this.line, this.checks);
  final String line;
  final List<DiagnosticCheck> checks;

  static Map<String, dynamic> map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static bool validPoint(Map<String, dynamic> p) =>
      p['latitude'] is num &&
      p['longitude'] is num &&
      (p['latitude'] as num).isFinite &&
      (p['longitude'] as num).isFinite &&
      (p['latitude'] as num).abs() <= 90 &&
      (p['longitude'] as num).abs() <= 180;

  static bool sameDays(Object? a, Object? b) =>
      a is List &&
      b is List &&
      a.length == b.length &&
      a.toSet().containsAll(b) &&
      a.toSet().length == a.length;

  factory CollectionDiagnostic.evaluate({
    required String uid,
    required String routeId,
    required Map<String, dynamic> profile,
    required Map<String, dynamic> binding,
    required Map<String, dynamic> entry,
    required Map<String, dynamic>? liveLink,
    required Map<String, dynamic>? program,
    required Map<String, dynamic>? scale,
    required Map<String, dynamic>? vehicle,
    required Map<String, dynamic>? execution,
    required Map<String, dynamic>? telemetry,
    required DateTime now,
  }) {
    final checks = <DiagnosticCheck>[];
    void check(String title, bool ok, String yes, String no) => checks.add(
      DiagnosticCheck(
        title,
        ok ? DiagnosticStatus.ok : DiagnosticStatus.blocked,
        ok ? yes : no,
      ),
    );
    final cfg = map(entry['configuracao']);
    final line = cfg['linhaNome']?.toString() ?? routeId;
    final point = map(map(profile['endereco'])['pontoColeta']);
    final approvedPoint = map(binding['pontoColeta']);
    check(
      'Ponto de coleta',
      validPoint(point),
      'Ponto salvo no cadastro.',
      'O morador precisa salvar um ponto de coleta válido.',
    );
    final precision = approvedPoint['precisao'];
    check(
      'Associação aprovada',
      binding['aprovado'] == true &&
          binding['moradorUid'] == uid &&
          validPoint(approvedPoint) &&
          validPoint(point) &&
          point['latitude'] == approvedPoint['latitude'] &&
          point['longitude'] == approvedPoint['longitude'] &&
          precision is num &&
          precision.isFinite &&
          precision > 0 &&
          precision <= 15,
      'Associação corresponde ao ponto atual.',
      'Revise e aprove a associação para o ponto atual do morador.',
    );
    OperationalCollectionLink? link;
    try {
      link = OperationalCollectionLink.fromMap(cfg);
    } catch (_) {
      /* Report below. */
    }
    check(
      'Catálogo do percurso',
      link != null && link.routeId == routeId && link.publicId == routeId,
      'Catálogo operacional válido.',
      'Revise o catálogo, a cobertura e a identificação do percurso.',
    );
    if (link == null) return CollectionDiagnostic(line, checks);
    final passes = entry['passagensIds'];
    final permitted = map(liveLink?['passagensPermitidas']);
    final streetConfirmed =
        validPoint(approvedPoint) &&
        precision is num &&
        passes is List &&
        passes.isNotEmpty &&
        passes.toSet().length == passes.length &&
        passes.every((id) {
          final found = link!.matcher.passes.where((p) => p.id == id);
          if (found.length != 1 || permitted[id] != found.single.streetId) {
            return false;
          }
          final match = link.matcher.match(
            TelemetryPoint(
              latitude: (approvedPoint['latitude'] as num).toDouble(),
              longitude: (approvedPoint['longitude'] as num).toDouble(),
              accuracy: precision.toDouble(),
              timestamp: now,
            ),
            now,
            activePassId: id as String,
          );
          return match != null && found.single.serves(match.position);
        });
    check(
      'Rua e lado atendido',
      streetConfirmed,
      'Passagens aprovadas atendem o ponto pela geometria e pelo lado.',
      'Revise rua, lado atendido e passagens autorizadas; proximidade sozinha não confirma atendimento.',
    );
    check(
      'Vínculo publicado',
      liveLink != null &&
          liveLink['rotaId'] == routeId &&
          liveLink['publicId'] == routeId &&
          liveLink['revisao'] == link.revision &&
          liveLink['habilitado'] == true &&
          liveLink['catalogoAprovado'] == true &&
          liveLink['somenteTeste'] == false &&
          map(liveLink['moradores'])[uid] == true &&
          sameDays(liveLink['diasSemana'], cfg['diasSemana']) &&
          liveLink['escalaId'] == cfg['escalaId'] &&
          liveLink['validoDe'] == cfg['validoDe'] &&
          liveLink['validoAte'] == cfg['validoAte'],
      'Vínculo publicado corresponde à revisão aprovada.',
      'Reabra a revisão e aprove novamente: vínculo ausente ou divergente.',
    );
    check(
      'Calendário por ponto',
      program != null &&
          program['revisao'] == link.revision &&
          program['validoAte'] == cfg['validoAte'] &&
          sameDays(program['diasSemana'], cfg['diasSemana']),
      'Calendário publicado corresponde às linhas aprovadas para o ponto.',
      'Republique a associação para atualizar o calendário por ponto.',
    );
    check(
      'Vigência',
      !now.isBefore(link.start) && now.isBefore(link.end),
      'Associação dentro da vigência.',
      'Associação fora da vigência; revise as datas.',
    );
    final weekday = now.toUtc().subtract(const Duration(hours: 3)).weekday;
    checks.add(
      DiagnosticCheck(
        'Coleta prevista hoje',
        link.days.contains(weekday)
            ? DiagnosticStatus.ok
            : DiagnosticStatus.waiting,
        link.days.contains(weekday)
            ? 'Hoje é dia de atendimento em Belém.'
            : 'Hoje não está nos dias desta linha; não se esperam alertas desta execução hoje.',
      ),
    );
    check(
      'Escala e recurso operacional',
      scale != null &&
          scale['status'] == 'Ativa' &&
          (scale['rotasIds'] is List &&
              (scale['rotasIds'] as List).contains(routeId)) &&
          sameDays(scale['diasSemana'], cfg['diasSemana']) &&
          (scale['motoristaUid'] is String &&
              (scale['motoristaUid'] as String).isNotEmpty) &&
          ((scale['veiculoId'] ?? '') == ''
              ? scale['identificadorExecucao'] is String &&
                    (scale['identificadorExecucao'] as String).isNotEmpty
              : vehicle?['ativo'] == true),
      'Escala ativa, motorista atribuído e recurso operacional disponível.',
      'Confira a escala ativa, seus dias, o motorista e o veículo ou identificador de execução.',
    );
    CollectionExecutionEvent? event;
    try {
      if (execution != null) {
        event = CollectionExecutionEvent.fromMap(execution);
      }
    } catch (_) {
      /* Report below. */
    }
    checks.add(
      DiagnosticCheck(
        'Execução do caminhão',
        event != null && event.revision == link.revision && event.activeAt(now)
            ? DiagnosticStatus.ok
            : DiagnosticStatus.waiting,
        event != null && event.revision == link.revision && event.activeAt(now)
            ? 'Início de coleta publicado para esta revisão.'
            : 'Sem execução ativa válida: confira início, pausa ou conclusão no GPSColetaRT.',
      ),
    );
    PublicCollectionSample? sample;
    try {
      if (telemetry != null) sample = PublicCollectionSample.fromMap(telemetry);
    } catch (_) {
      /* Report below. */
    }
    final gps =
        sample != null &&
        sample.availableAt(now) &&
        sample.sample.location.revision == link.revision &&
        event != null &&
        event.activeAt(now) &&
        event.revision == link.revision &&
        sample.sample.sessionId == event.sessionId &&
        permitted[sample.sample.location.passId] ==
            sample.sample.location.streetId;
    checks.add(
      DiagnosticCheck(
        'GPS público recente',
        gps ? DiagnosticStatus.ok : DiagnosticStatus.waiting,
        gps
            ? 'Posição recente, precisa e vinculada à execução e passagem autorizada.'
            : 'Sem posição apta nesta consulta: confira conexão, precisão, revisão e sessão do GPSColetaRT.',
      ),
    );
    return CollectionDiagnostic(line, List.unmodifiable(checks));
  }
}
