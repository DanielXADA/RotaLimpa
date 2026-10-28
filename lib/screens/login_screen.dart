import '../app/product_scope.dart';
import '../core/config/env.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app/app_routes.dart';
import '../features/auth/auth.dart';
import '../utils/app_colors.dart';
import 'driver_qr_login_screen.dart';

/// Tela de Login Mobile corporativa com Design System fluido e amigável,
/// separação clara entre Modo Login e Modo Registo, orquestrada via [AuthCubit].
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => AuthCubit(), child: const _LoginView());
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();

  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();

  // TAREFA 1: Controle de modo de autenticação (Modo Login padrão vs Modo Registo)
  final bool _isLogin = true;
  bool _ocultarSenha = true;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  /// Limpa qualquer SnackBar ativo na tela (chamado automaticamente ao digitar).
  void _limparSnackBarSeAberto() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  void _executarAutenticacao(BuildContext context) {
    // Fecha teclado virtual
    FocusScope.of(context).unfocus();

    final cubit = context.read<AuthCubit>();

    // Prevenção contra duplo clique no nível de invocação
    if (cubit.state is AuthLoading) return;

    final email = _emailController.text;
    final senha = _senhaController.text;

    cubit.login(
      email: email,
      senha: senha,
      allowDriverId: ProductScope.of(context) == AppAudience.driver,
      requireProfile: ProductScope.of(context) != AppAudience.admin,
      allowCpf:
          ProductScope.of(context) == AppAudience.citizen &&
          Env.cpfLoginEndpoint.isNotEmpty,
    );
  }

  Future<void> _entrarComQr(BuildContext context) async {
    _limparSnackBarSeAberto();
    final payload = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const DriverQrLoginScreen()),
    );
    if (!context.mounted || payload == null) return;
    context.read<AuthCubit>().loginWithDriverQr(payload);
  }

  Future<void> _exibirEsqueciSenha(BuildContext context) async {
    _limparSnackBarSeAberto();
    final email = _emailController.text.trim();
    String mensagem;
    if (!email.contains('@')) {
      mensagem = 'Informe o e-mail da sua conta para redefinir a senha.';
    } else {
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
        mensagem =
            'Se este e-mail estiver cadastrado, você receberá as instruções para criar uma nova senha.';
      } on FirebaseAuthException catch (error) {
        mensagem = error.code == 'network-request-failed'
            ? 'Não foi possível enviar agora. Confira a conexão e tente novamente.'
            : 'Não foi possível solicitar a redefinição da senha.';
      } catch (_) {
        mensagem = 'Não foi possível solicitar a redefinição da senha.';
      }
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.navy,
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.info_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mensagem,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Exibe SnackBar vermelho elegante para falhas de validação ou do Firebase
  void _exibirErroSnackBar(BuildContext context, String mensagem) {
    _limparSnackBarSeAberto();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mensagem,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  height: 1.3,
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
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is AuthSuccess) {
              if (ProductScope.of(context) == AppAudience.admin) {
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil(AppRoutes.admin, (_) => false);
              } else if (!state.isMotorista) {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.citizenDashboard,
                  (route) => false,
                  arguments: {
                    'email': state.email,
                    'nome': state.nome,
                    'userId': state.userId,
                  },
                );
              } else {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.driverMap,
                  (route) => false,
                  arguments: {
                    'email': state.email,
                    'nome': state.nome,
                    'userId': state.userId,
                  },
                );
              }
            }

            if (state is AuthFailure) {
              _exibirErroSnackBar(context, state.errorMessage);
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
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.navy.withValues(alpha: 0.08),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Faixa de destaque visual no topo (Verde Operacional)
                          Container(
                            height: 6,
                            width: double.infinity,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                          ),

                          Padding(
                            padding: const EdgeInsets.fromLTRB(28, 32, 28, 36),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Logomarca Oficial Rota Limpa
                                Center(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.asset(
                                      'assets/images/LogomarcaCompleta.jpg',
                                      height: 90,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Center(
                                  child: Text(
                                    _isLogin
                                        ? (ProductScope.of(context) ==
                                                  AppAudience.combined
                                              ? 'Acompanhe a coleta do seu bairro em tempo real'
                                              : ProductScope.of(context).title)
                                        : 'Cadastro de Novo Motorista',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 28),

                                // TAREFA 3: AnimatedOpacity para feedback visual de bloqueio dinâmico durante AuthLoading
                                AnimatedOpacity(
                                  duration: const Duration(milliseconds: 200),
                                  opacity: isCarregando ? 0.65 : 1.0,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Campo: E-mail Corporativo
                                      Text(
                                        ProductScope.of(context) ==
                                                    AppAudience.driver ||
                                                ProductScope.of(context) ==
                                                    AppAudience.combined
                                            ? (ProductScope.of(context) ==
                                                      AppAudience.driver
                                                  ? 'ID DO MOTORISTA OU E-MAIL'
                                                  : 'E-MAIL CORPORATIVO')
                                            : (ProductScope.of(context) ==
                                                          AppAudience.citizen &&
                                                      Env
                                                          .cpfLoginEndpoint
                                                          .isNotEmpty
                                                  ? 'E-MAIL OU CPF'
                                                  : 'E-MAIL'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                          color: isCarregando
                                              ? AppColors.borderMedium
                                              : AppColors.navy,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextField(
                                        controller: _emailController,
                                        enabled: !isCarregando,
                                        autofillHints:
                                            ProductScope.of(context) ==
                                                AppAudience.admin
                                            ? const <String>[]
                                            : const [AutofillHints.username],
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        onChanged: (_) =>
                                            _limparSnackBarSeAberto(),
                                        style: const TextStyle(
                                          color: AppColors.textDark,
                                          fontSize: 15,
                                        ),
                                        decoration: InputDecoration(
                                          hintText:
                                              ProductScope.of(context) ==
                                                  AppAudience.citizen
                                              ? (Env.cpfLoginEndpoint.isNotEmpty
                                                    ? 'E-mail ou CPF'
                                                    : 'seuemail@exemplo.com')
                                              : (ProductScope.of(context) ==
                                                        AppAudience.driver
                                                    ? 'RL-XXXXXXXXXXXX'
                                                    : 'seuemail@empresa.com'),
                                          hintStyle: const TextStyle(
                                            color: AppColors.borderMedium,
                                            fontSize: 14,
                                          ),
                                          prefixIcon: Icon(
                                            Icons.email_outlined,
                                            color: isCarregando
                                                ? AppColors.borderMedium
                                                : AppColors.primary,
                                          ),
                                          filled: true,
                                          fillColor: isCarregando
                                              ? AppColors.background.withValues(
                                                  alpha: 0.5,
                                                )
                                              : AppColors.background,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 16,
                                              ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide(
                                              color: AppColors.borderLight
                                                  .withValues(alpha: 0.8),
                                              width: 1.2,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide(
                                              color: AppColors.borderLight
                                                  .withValues(alpha: 0.8),
                                              width: 1.2,
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: const BorderSide(
                                              color: AppColors.primary,
                                              width: 2.0,
                                            ),
                                          ),
                                          disabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide(
                                              color: AppColors.borderLight
                                                  .withValues(alpha: 0.4),
                                              width: 1.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (ProductScope.of(context) ==
                                          AppAudience.driver) ...[
                                        const SizedBox(height: 12),
                                        SizedBox(
                                          height: 50,
                                          child: OutlinedButton.icon(
                                            onPressed: isCarregando
                                                ? null
                                                : () => _entrarComQr(context),
                                            icon: const Icon(
                                              Icons.qr_code_scanner_rounded,
                                            ),
                                            label: const Text(
                                              'Escanear QR Code do crachá',
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 18),

                                      // Campo: Senha de Acesso
                                      Text(
                                        ProductScope.of(context) ==
                                                AppAudience.driver
                                            ? 'PIN OU SENHA DE ACESSO'
                                            : 'SENHA DE ACESSO',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                          color: isCarregando
                                              ? AppColors.borderMedium
                                              : AppColors.navy,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextField(
                                        controller: _senhaController,
                                        enabled: !isCarregando,
                                        autofillHints:
                                            ProductScope.of(context) ==
                                                AppAudience.admin
                                            ? const <String>[]
                                            : const [AutofillHints.password],
                                        obscureText: _ocultarSenha,
                                        textInputAction: TextInputAction.done,
                                        onChanged: (_) =>
                                            _limparSnackBarSeAberto(),
                                        onSubmitted: isCarregando
                                            ? null
                                            : (_) => _executarAutenticacao(
                                                context,
                                              ),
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
                                          prefixIcon: Icon(
                                            Icons.lock_outline_rounded,
                                            color: isCarregando
                                                ? AppColors.borderMedium
                                                : AppColors.primary,
                                          ),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _ocultarSenha
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                              color: isCarregando
                                                  ? AppColors.borderMedium
                                                  : AppColors.navy,
                                            ),
                                            onPressed: isCarregando
                                                ? null
                                                : () {
                                                    setState(() {
                                                      _ocultarSenha =
                                                          !_ocultarSenha;
                                                    });
                                                  },
                                          ),
                                          filled: true,
                                          fillColor: isCarregando
                                              ? AppColors.background.withValues(
                                                  alpha: 0.5,
                                                )
                                              : AppColors.background,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 16,
                                              ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide(
                                              color: AppColors.borderLight
                                                  .withValues(alpha: 0.8),
                                              width: 1.2,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide(
                                              color: AppColors.borderLight
                                                  .withValues(alpha: 0.8),
                                              width: 1.2,
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: const BorderSide(
                                              color: AppColors.primary,
                                              width: 2.0,
                                            ),
                                          ),
                                          disabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide(
                                              color: AppColors.borderLight
                                                  .withValues(alpha: 0.4),
                                              width: 1.0,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Recuperação de senha disponível apenas no modo de login.
                                      if (_isLogin) ...[
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: isCarregando
                                                ? null
                                                : () => _exibirEsqueciSenha(
                                                    context,
                                                  ),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.primary,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 4,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Text(
                                              'Esqueceu a senha?',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 24),

                                      // Botão Principal ("Entrar")
                                      SizedBox(
                                        height: 52,
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            foregroundColor: Colors.white,
                                            disabledBackgroundColor: AppColors
                                                .primary
                                                .withValues(alpha: 0.65),
                                            elevation: isCarregando ? 0 : 2,
                                            shadowColor: AppColors.primary
                                                .withValues(alpha: 0.3),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                          onPressed: isCarregando
                                              ? null
                                              : () => _executarAutenticacao(
                                                  context,
                                                ),
                                          child: isCarregando
                                              ? const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.5,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                          Color
                                                        >(Colors.white),
                                                  ),
                                                )
                                              : const Text(
                                                  'Entrar',
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 18),

                                      // Cadastro disponível somente para cidadãos.
                                      if (ProductScope.of(
                                        context,
                                      ).allowsRegistration)
                                        Center(
                                          child: TextButton(
                                            onPressed: isCarregando
                                                ? null
                                                : () {
                                                    _limparSnackBarSeAberto();
                                                    Navigator.of(
                                                      context,
                                                    ).pushNamed(
                                                      AppRoutes.register,
                                                    );
                                                  },
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            child: const Text.rich(
                                              TextSpan(
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: AppColors.textMuted,
                                                ),
                                                children: [
                                                  TextSpan(
                                                    text: 'Não tem conta? ',
                                                  ),
                                                  TextSpan(
                                                    text: 'Cadastre-se',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
