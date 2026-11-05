import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/collection_diagnostic.dart';
import '../services/collection_diagnostic_service.dart';
import '../widgets/admin_design.dart';

class AdminResidentDiagnosticScreen extends StatefulWidget {
  const AdminResidentDiagnosticScreen({super.key, this.inspect});
  final Future<ResidentDiagnosticReport> Function(String)? inspect;
  @override
  State<AdminResidentDiagnosticScreen> createState() => _DiagnosticState();
}

class _DiagnosticState extends State<AdminResidentDiagnosticScreen> {
  final email = TextEditingController();
  bool busy = false;
  String? error;
  ResidentDiagnosticReport? report;
  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> inspect() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
      report = null;
    });
    try {
      final result =
          await (widget.inspect ?? CollectionDiagnosticService().inspect)(
            email.text,
          );
      if (mounted) setState(() => report = result);
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(
          () => error = e.code == 'permission-denied'
              ? 'Sua sessão não autorizou esta consulta. Entre novamente na administração.'
              : 'Não foi possível concluir a consulta no servidor (${e.code}). Confira a conexão e tente novamente.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Não foi possível concluir o diagnóstico. Nenhum resultado parcial foi apresentado; tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Diagnóstico do atendimento')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const AdminPageHeader(
          title: 'Consultar atendimento do morador',
          eyebrow: 'Atendimento • diagnóstico por ponto',
          subtitle:
              'Confira o vínculo, a programação e a situação da execução para o ponto salvo.',
        ),
        const AdminNotice(
          'A consulta apresenta os registros disponíveis e não envia notificações. Confira o recebimento dos avisos no aplicativo do morador.',
          icon: Icons.fact_check_outlined,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: email,
          enabled: !busy,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'E-mail do morador'),
          onSubmitted: (_) => inspect(),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: busy ? null : inspect,
          icon: const Icon(Icons.fact_check_outlined),
          label: Text(busy ? 'Consultando…' : 'Consultar atendimento'),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (report != null) ...[
          const SizedBox(height: 20),
          Text(
            '${report!.name} • Consulta em ${report!.checkedAt.toLocal()}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            'Retrato do momento da consulta. Consulte novamente após corrigir uma pendência ou iniciar o percurso.',
          ),
          for (final line in report!.lines)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.line,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final check in line.checks)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          switch (check.status) {
                            DiagnosticStatus.ok => Icons.check_circle_outline,
                            DiagnosticStatus.blocked => Icons.error_outline,
                            DiagnosticStatus.waiting => Icons.schedule,
                          },
                          color: switch (check.status) {
                            DiagnosticStatus.ok => Colors.green,
                            DiagnosticStatus.blocked => Theme.of(
                              context,
                            ).colorScheme.error,
                            DiagnosticStatus.waiting => Colors.orange.shade800,
                          },
                        ),
                        title: Text(check.title),
                        subtitle: Text(check.detail),
                      ),
                  ],
                ),
              ),
            ),
          const Text(
            'GPS apto não confirma aviso entregue nem passagem pelo ponto. A proximidade exige sequência de posições, rua, sentido e progresso. Permissão de notificações, aplicativo aberto e recebimento precisam ser conferidos no celular do morador.',
          ),
        ],
      ],
    ),
  );
}
