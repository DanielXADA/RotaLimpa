import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/collection_route_model.dart';
import '../services/route_service.dart';
import '../utils/app_colors.dart';
import 'route_map_screen.dart';

class WeeklyRoutesScreen extends StatefulWidget {
  final RouteService routeService;
  final String? Function()? emailAtual;
  final String? Function()? uidAtual;
  WeeklyRoutesScreen({
    super.key,
    RouteService? routeService,
    this.emailAtual,
    this.uidAtual,
  }) : routeService = routeService ?? RouteService();
  @override
  State<WeeklyRoutesScreen> createState() => _WeeklyRoutesScreenState();
}

class _WeeklyRoutesScreenState extends State<WeeklyRoutesScreen> {
  late Future<List<CollectionRouteModel>> _rotas;
  @override
  void initState() {
    super.initState();
    _rotas = _carregar();
  }

  Future<List<CollectionRouteModel>> _carregar() async {
    final email = widget.emailAtual != null
        ? widget.emailAtual!()
        : FirebaseAuth.instance.currentUser?.email;
    if (email == null || email.trim().isEmpty) {
      throw StateError('Entre na sua conta para consultar as rotas.');
    }
    final uid = widget.uidAtual != null
        ? widget.uidAtual!()
        : widget.emailAtual != null
        ? null
        : FirebaseAuth.instance.currentUser?.uid;
    final rotas = await widget.routeService.listarRotasDoMotorista(email);
    final hoje = DateTime.now();
    final minhas = rotas
        .where(
          (r) => r.pertenceAoMotorista(email, uid: uid) && r.naSemanaDe(hoje),
        )
        .toList();
    minhas.sort((a, b) {
      if (a.dataColeta == null && b.dataColeta == null) {
        final turno = a.ordemTurno.compareTo(b.ordemTurno);
        return turno != 0 ? turno : a.id.compareTo(b.id);
      }
      if (a.dataColeta == null) return 1;
      if (b.dataColeta == null) return -1;
      final ordem = a.dataColeta!.compareTo(b.dataColeta!);
      return ordem != 0 ? ordem : a.id.compareTo(b.id);
    });
    return minhas;
  }

  void _recarregar() => setState(() => _rotas = _carregar());
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Minhas Rotas da Semana'),
      actions: [
        IconButton(
          onPressed: _recarregar,
          icon: const Icon(Icons.refresh),
          tooltip: 'Atualizar rotas',
        ),
      ],
    ),
    body: FutureBuilder<List<CollectionRouteModel>>(
      future: _rotas,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Não foi possível consultar suas rotas. Confira a conexão e se sua conta está conectada.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _recarregar,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          );
        }
        final rotas = snapshot.data ?? [];
        if (rotas.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nenhuma rota atribuída a você nesta semana.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rotas.length,
          itemBuilder: (context, index) {
            final rota = rotas[index];
            final disponivel = rota.disponivelEm(DateTime.now());
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.route, color: AppColors.white),
                ),
                title: Text(
                  rota.descricaoData,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Bairro: ${rota.bairro}\nVeículo: ${rota.veiculo}\nTurno: ${rota.turno}\nHorário: ${rota.horarioVariavel ? 'conforme as rotas anteriores' : 'não definido'}\nTempo estimado: ${rota.tempoEstimado}\nStatus: ${rota.status}',
                ),
                trailing: Icon(
                  disponivel ? Icons.arrow_forward_ios : Icons.event,
                ),
                onTap: disponivel || rota.recorrente
                    ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              RouteMapScreen(rotaInicialModel: rota),
                        ),
                      )
                    : null,
              ),
            );
          },
        );
      },
    ),
  );
}
