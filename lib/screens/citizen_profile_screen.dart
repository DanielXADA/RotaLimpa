import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/citizen_experience_store.dart';
import '../widgets/citizen_profile_editor.dart';
import '../app/app_routes.dart';
import '../utils/app_colors.dart';
import 'citizen_pickup_point_screen.dart';

class CitizenProfileScreen extends StatefulWidget {
  const CitizenProfileScreen({
    super.key,
    required this.store,
    this.firestore,
    this.auth,
  });
  final CitizenExperienceStore store;
  final FirebaseFirestore? firestore;
  final FirebaseAuth? auth;
  @override
  State<CitizenProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends State<CitizenProfileScreen>
    with WidgetsBindingObserver {
  FirebaseAuth get auth => widget.auth ?? FirebaseAuth.instance;
  FirebaseFirestore get db => widget.firestore ?? FirebaseFirestore.instance;
  static const channel = MethodChannel('br.com.rotalimpa/notificacoes');
  Map<String, dynamic> profile = {};
  String? owner;
  bool loading = true, failed = false, permission = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    checkPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> load() async {
    try {
      final uid = auth.currentUser?.uid;
      if (uid == null) throw StateError('Sessão encerrada');
      final doc = await db
          .collection('usuarios')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      if (!mounted || auth.currentUser?.uid != uid) return;
      setState(() {
        profile = doc.data() ?? {};
        owner = uid;
        loading = false;
        failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> checkPermission() async {
    try {
      permission = await channel.invokeMethod<bool>('checkPermission') == true;
    } catch (_) {
      permission = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> notificationSettings() async {
    try {
      await channel.invokeMethod<bool>('openNotificationSettings');
    } catch (_) {
      try {
        await channel.invokeMethod<bool>('requestPermission');
      } catch (_) {
        /* Platform unavailable. */
      }
    }
    await checkPermission();
  }

  Future<void> edit() async {
    final uid = owner;
    if (uid == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => CitizenProfileEditor(
        name: profile['nome']?.toString() ?? '',
        phone: profile['telefone']?.toString() ?? '',
        save: (name, phone) async {
          if (auth.currentUser?.uid != uid) throw StateError('Sessão alterada');
          await db
              .collection('usuarios')
              .doc(uid)
              .update({'nome': name, 'telefone': phone})
              .timeout(const Duration(seconds: 15));
          if (!mounted || auth.currentUser?.uid != uid) {
            throw StateError('Sessão alterada');
          }
          await load();
        },
      ),
    );
  }

  void help(String title, String body) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Seu perfil',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        if (loading) const LinearProgressIndicator(),
        if (failed)
          Card(
            child: ListTile(
              title: const Text('Não foi possível consultar seus dados'),
              trailing: IconButton(
                onPressed: load,
                tooltip: 'Tentar novamente',
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.mint,
                  child: Icon(
                    Icons.person_outline,
                    color: AppColors.operationalGreenDark,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  profile['nome']?.toString() ?? 'Minha conta',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (profile['email'] is String) Text(profile['email']),
                if (profile['telefone'] is String) Text(profile['telefone']),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: loading || failed ? null : edit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar meus dados'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.place_outlined),
            title: const Text('Meu ponto de coleta'),
            subtitle: const Text(
              'Confira onde deixar seu lixo e ajuste o marcador.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const CitizenPickupPointScreen(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: ListTile(
            leading: const Icon(Icons.map_outlined),
            title: const Text('Mapa da região'),
            subtitle: const Text(
              'Consulte o entorno. O acompanhamento do caminhão fica no atendimento da coleta.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, AppRoutes.citizenMap),
          ),
        ),
        const SizedBox(height: 24),
        Text('Avisos da coleta', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'As opções abaixo controlam as notificações neste aparelho. Os avisos observados continuam disponíveis no histórico do app.',
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            permission
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
          ),
          title: Text(
            permission
                ? 'Notificações permitidas no Android'
                : 'Confira a permissão do Android',
          ),
          subtitle: const Text(
            'Nesta versão, mantenha o app aberto para receber os avisos da operação.',
          ),
          onTap: notificationSettings,
          trailing: const Icon(Icons.settings_outlined),
        ),
        for (final entry in {
          'started': 'Início do percurso',
          'approaching': 'Aproximação do caminhão',
          'imminent': 'Preparar o lixo',
          'passed': 'Retorno após a passagem',
        }.entries)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.value),
            value: widget.store.enabled(entry.key),
            onChanged: (value) =>
                widget.store.setNoticeEnabled(entry.key, value),
          ),
        const SizedBox(height: 24),
        Text(
          'Aparência e acessibilidade',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mode in ThemeMode.values)
              ChoiceChip(
                label: Text(switch (mode) {
                  ThemeMode.system => 'Sistema',
                  ThemeMode.light => 'Claro',
                  ThemeMode.dark => 'Escuro',
                }),
                selected: widget.store.mode == mode,
                onSelected: (_) => widget.store.appearance(theme: mode),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Alto contraste'),
          value: widget.store.highContrast,
          onChanged: (v) => widget.store.appearance(contrast: v),
        ),
        Text(
          'Tamanho adicional do texto: ${(widget.store.fontScale * 100).round()}%',
        ),
        Slider(
          min: 1,
          max: 1.5,
          divisions: 5,
          value: widget.store.fontScale,
          label: '${(widget.store.fontScale * 100).round()}%',
          onChanged: (v) => widget.store.appearance(scale: v),
        ),
        const Text(
          'A ampliação respeita também o tamanho de texto definido no seu aparelho.',
        ),
        const SizedBox(height: 24),
        Text('Ajuda rápida', style: Theme.of(context).textTheme.titleLarge),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Onde devo marcar meu ponto?'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => help(
            'Seu ponto de coleta',
            'Marque próximo à entrada do imóvel, junto à rua onde o caminhão recolhe o lixo. Se houver ponto compartilhado aprovado, siga a orientação desse local. Seu ponto não muda quando você sai de casa.',
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Quando o mapa fica disponível?'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => help(
            'Acompanhar a coleta',
            'O mapa é liberado quando o caminhão se aproxima do ponto aprovado. Depois da passagem, esse acompanhamento termina. Posições antigas ou sem confirmação não são apresentadas como atuais.',
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Como é definida minha programação?'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => help(
            'Sua programação',
            'Os dias vêm das linhas aprovadas para seu ponto. Linhas diferentes podem atender o mesmo local em dias diferentes. O CEP e o bairro ajudam a localizar o endereço.',
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Sair da sua conta?'),
                content: const Text(
                  'Você precisará entrar novamente para consultar seu atendimento.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Continuar no app'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Sair'),
                  ),
                ],
              ),
            );
            if (confirmed != true) return;
            try {
              await auth.signOut();
              await widget.store.bind(null);
              if (context.mounted) {
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
              }
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Não foi possível sair agora. Tente novamente.',
                    ),
                  ),
                );
              }
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('Sair da conta'),
        ),
        const SizedBox(height: 24),
        const Text(
          'Rota Limpa • seu ponto, sua programação, seus avisos.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}
