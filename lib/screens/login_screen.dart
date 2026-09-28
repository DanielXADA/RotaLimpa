import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app/app_routes.dart';
import '../features/auth/auth.dart';
import '../utils/app_colors.dart';

/// Tela de Login corporativa com Design System Geométrico (BorderRadius.zero),
/// alinhado ao padrão do painel Web e orquestrado via [AuthCubit].
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AuthCubit(),
      child: const _LoginView(),
    );
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();

  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();

  bool _modoCadastro = false;
  bool _ocultarSenha = true;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  void _executarAutenticacao(BuildContext context) {
    // Fecha teclado virtual
    FocusScope.of(context).unfocus();

    final cubit = context.read<AuthCubit>();
    final email = _emailController.text;
    final senha = _senhaController.text;

    // 1. Validação local pelo Cubit
    final erroValidacao = cubit.validarCredenciais(
      email: email,
      senha: senha,
    );

    if (erroValidacao != null) {
      _exibirAlertaGeometrico(context, erroValidacao);
      return;
    }

    // 2. Disparo da ação no Cubit
    if (_modoCadastro) {
      cubit.cadastrar(email: email, senha: senha);
    } else {
      cubit.login(email: email, senha: senha);
    }
  }

  void _exibirAlertaGeometrico(BuildContext context, String mensagem) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        margin: const EdgeInsets.all(16),
        content: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.white,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mensagem,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: BlocConsumer<AuthCubit, AuthState>(
        listener: (context, state) {
          if (state is AuthSuccess) {
            Navigator.of(context).pushNamedAndRemoveUntil(
              AppRoutes.driverMap,
              (route) => false,
              arguments: {
                'email': state.email,
              },
            );
          }

          if (state is AuthFailure) {
            _exibirAlertaGeometrico(context, state.errorMessage);
          }
        },
        builder: (context, state) {
          final isCarregando = state is AuthLoading;

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.rectangle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 20,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Faixa decorativa geométrica corporativa (Verde Operacional)
                      Container(
                        height: 5,
                        width: double.infinity,
                        color: AppColors.operationalGreen,
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 32, 28, 36),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Ícone e Identidade Visual Urbana
                              Center(
                                child: Container(
                                  width: 68,
                                  height: 68,
                                  color: AppColors.navy,
                                  child: const Icon(
                                    Icons.local_shipping,
                                    size: 38,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              const Center(
                                child: Text(
                                  'ROTA LIMPA',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 2.0,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Center(
                                child: Text(
                                  'SISTEMA DE GESTÃO DE COLETA URBANA',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.0,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 28),

                              // Campo: E-mail Corporativo
                              Text(
                                'E-MAIL CORPORATIVO',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                  color: isCarregando
                                      ? AppColors.borderMedium
                                      : AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _emailController,
                                enabled: !isCarregando,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  color: AppColors.textDark,
                                  fontSize: 15,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'motorista@urbanalimpa.com',
                                  hintStyle: TextStyle(
                                    color: AppColors.borderMedium,
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.email_outlined,
                                    color: AppColors.navy,
                                  ),
                                  filled: true,
                                  fillColor: AppColors.background,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 16,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.borderLight,
                                      width: 1.5,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.borderLight,
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.operationalGreen,
                                      width: 2.0,
                                    ),
                                  ),
                                  disabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.borderLight,
                                      width: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),

                              // Campo: Senha de Acesso
                              Text(
                                'SENHA DE ACESSO',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                  color: isCarregando
                                      ? AppColors.borderMedium
                                      : AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _senhaController,
                                enabled: !isCarregando,
                                obscureText: _ocultarSenha,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) =>
                                    _executarAutenticacao(context),
                                style: const TextStyle(
                                  color: AppColors.textDark,
                                  fontSize: 15,
                                ),
                                decoration: InputDecoration(
                                  hintText: '••••••••',
                                  hintStyle: const TextStyle(
                                    color: AppColors.borderMedium,
                                    fontSize: 14,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                    color: AppColors.navy,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _ocultarSenha
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: AppColors.navy,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _ocultarSenha = !_ocultarSenha;
                                      });
                                    },
                                  ),
                                  filled: true,
                                  fillColor: AppColors.background,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 16,
                                  ),
                                  border: const OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.borderLight,
                                      width: 1.5,
                                    ),
                                  ),
                                  enabledBorder: const OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.borderLight,
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: const OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.operationalGreen,
                                      width: 2.0,
                                    ),
                                  ),
                                  disabledBorder: const OutlineInputBorder(
                                    borderRadius: BorderRadius.zero,
                                    borderSide: BorderSide(
                                      color: AppColors.borderLight,
                                      width: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 28),

                              // Botão Principal Geométrico (Verde Operacional)
                              SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        AppColors.operationalGreen,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.zero,
                                    ),
                                  ),
                                  onPressed: isCarregando
                                      ? null
                                      : () => _executarAutenticacao(context),
                                  child: isCarregando
                                      ? const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: Colors.white,
                                              ),
                                            ),
                                            SizedBox(width: 12),
                                            Text(
                                              'PROCESSANDO...',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 1.2,
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          _modoCadastro
                                              ? 'CADASTRAR MOTORISTA'
                                              : 'ACESSAR SISTEMA',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Alternância de Modo (Entrar / Criar Conta)
                              SizedBox(
                                height: 48,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.navy,
                                    side: const BorderSide(
                                      color: AppColors.navy,
                                      width: 1.5,
                                    ),
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.zero,
                                    ),
                                  ),
                                  onPressed: isCarregando
                                      ? null
                                      : () {
                                          setState(() {
                                            _modoCadastro = !_modoCadastro;
                                          });
                                          context.read<AuthCubit>().reset();
                                        },
                                  child: Text(
                                    _modoCadastro
                                        ? 'JÁ POSSUI CONTA? FAZER LOGIN'
                                        : 'PRIMEIRO ACESSO? CRIAR CONTA',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
