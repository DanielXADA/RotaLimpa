import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_routes.dart';
import '../../../../utils/app_colors.dart';
import '../../../../utils/input_formatters.dart';
import '../cubit/registration_cubit.dart';
import '../cubit/registration_state.dart';

/// Tela corporativa de Cadastro Multi-Step (Wizard) para motoristas da coleta urbana.
class RegistrationStepperScreen extends StatelessWidget {
  const RegistrationStepperScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RegistrationCubit(),
      child: const _RegistrationStepperView(),
    );
  }
}

class _RegistrationStepperView extends StatefulWidget {
  const _RegistrationStepperView();

  @override
  State<_RegistrationStepperView> createState() =>
      _RegistrationStepperViewState();
}

class _RegistrationStepperViewState extends State<_RegistrationStepperView> {
  late final TextEditingController _nomeController;
  late final TextEditingController _cpfController;
  late final TextEditingController _emailController;
  late final TextEditingController _telefoneController;
  late final TextEditingController _cepController;
  late final TextEditingController _logradouroController;
  late final TextEditingController _bairroController;
  late final TextEditingController _cidadeController;
  late final TextEditingController _ufController;
  late final TextEditingController _numeroController;
  late final TextEditingController _complementoController;
  late final TextEditingController _senhaController;
  late final TextEditingController _confirmacaoSenhaController;

  bool _ocultarSenha = true;
  bool _ocultarConfirmacao = true;

  @override
  void initState() {
    super.initState();
    _nomeController = TextEditingController();
    _cpfController = TextEditingController();
    _emailController = TextEditingController();
    _telefoneController = TextEditingController();
    _cepController = TextEditingController();
    _logradouroController = TextEditingController();
    _bairroController = TextEditingController();
    _cidadeController = TextEditingController();
    _ufController = TextEditingController();
    _numeroController = TextEditingController();
    _complementoController = TextEditingController();
    _senhaController = TextEditingController();
    _confirmacaoSenhaController = TextEditingController();
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _cpfController.dispose();
    _emailController.dispose();
    _telefoneController.dispose();
    _cepController.dispose();
    _logradouroController.dispose();
    _bairroController.dispose();
    _cidadeController.dispose();
    _ufController.dispose();
    _numeroController.dispose();
    _complementoController.dispose();
    _senhaController.dispose();
    _confirmacaoSenhaController.dispose();
    super.dispose();
  }

  void _exibirAlerta(BuildContext context, String mensagem, {bool isErro = true}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isErro ? AppColors.error : AppColors.primary,
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Icon(
              isErro ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mensagem,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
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
      appBar: AppBar(
        title: const Text('Cadastro'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: BlocConsumer<RegistrationCubit, RegistrationState>(
          listener: (context, state) {
            if (state.errorMessage != null) {
              _exibirAlerta(context, state.errorMessage!, isErro: true);
            }

            if (state.cepErrorMessage != null) {
              _exibirAlerta(context, state.cepErrorMessage!, isErro: false);
            }

            // Sincroniza controllers com autopreenchimento de CEP
            if (_logradouroController.text != state.logradouro) {
              _logradouroController.text = state.logradouro;
            }
            if (_bairroController.text != state.bairro) {
              _bairroController.text = state.bairro;
            }
            if (_cidadeController.text != state.cidade) {
              _cidadeController.text = state.cidade;
            }
            if (_ufController.text != state.uf) {
              _ufController.text = state.uf;
            }

            if (state.status == RegistrationStatus.success) {
              _exibirAlerta(context, 'Cadastro realizado com sucesso!', isErro: false);
              Navigator.of(context).pushNamedAndRemoveUntil(
                AppRoutes.citizenDashboard,
                (route) => false,
                arguments: {'email': state.email},
              );
            }
          },
          builder: (context, state) {
            final isProcessando = state.status == RegistrationStatus.loading;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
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
                          // Faixa de destaque visual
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
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Stepper Header
                                _buildStepperHeader(state.currentStep),
                                const SizedBox(height: 24),

                                // Título e Descrição da Etapa Ativa
                                _buildStepTitle(state.currentStep),
                                const SizedBox(height: 20),

                                // Formulário da Etapa Atual com bloqueio de opacidade durante submissão
                                AnimatedOpacity(
                                  duration: const Duration(milliseconds: 200),
                                  opacity: isProcessando ? 0.6 : 1.0,
                                  child: _buildStepContent(context, state),
                                ),
                                const SizedBox(height: 28),

                                // Botões de Navegação do Stepper
                                _buildNavigationButtons(context, state),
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

  Widget _buildStepperHeader(int currentStep) {
    final etapas = ['Dados', 'Contatos', 'Endereço', 'Acesso'];

    return Row(
      children: List.generate(etapas.length * 2 - 1, (index) {
        if (index.isOdd) {
          final stepBefore = index ~/ 2;
          final isCompleted = currentStep > stepBefore;
          return Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.primary
                    : AppColors.borderLight.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }

        final stepIndex = index ~/ 2;
        final isActive = currentStep == stepIndex;
        final isCompleted = currentStep > stepIndex;

        return Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.primary
                    : (isActive ? AppColors.navy : AppColors.background),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isCompleted || isActive
                      ? Colors.transparent
                      : AppColors.borderLight,
                  width: 1.5,
                ),
              ),
              child: Center(
                child: isCompleted
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : Text(
                        '${stepIndex + 1}',
                        style: TextStyle(
                          color: isActive ? Colors.white : AppColors.textMuted,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              etapas[stepIndex],
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive ? AppColors.navy : AppColors.textMuted,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildStepTitle(int currentStep) {
    String titulo;
    String subtitulo;

    switch (currentStep) {
      case 0:
        titulo = '1. Dados Pessoais';
        subtitulo = 'Informe seus dados básicos para criar seu perfil no aplicativo.';
        break;
      case 1:
        titulo = '2. Contatos';
        subtitulo = 'Seu e-mail e telefone para receber avisos sobre a coleta no seu bairro.';
        break;
      case 2:
        titulo = '3. Seu Endereço';
        subtitulo = 'Informe onde você mora para saber quando o caminhão passa na sua rua.';
        break;
      case 3:
      default:
        titulo = '4. Segurança da Conta';
        subtitulo = 'Crie uma senha de acesso para acompanhar o caminhão em tempo real.';
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitulo,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildStepContent(BuildContext context, RegistrationState state) {
    final cubit = context.read<RegistrationCubit>();
    final isProcessando = state.status == RegistrationStatus.loading;

    switch (state.currentStep) {
      case 0:
        return Column(
          children: [
            _buildTextField(
              controller: _nomeController,
              label: 'NOME COMPLETO',
              hint: 'Ex: Carlos Alberto da Silva',
              icon: Icons.person_outline_rounded,
              enabled: !isProcessando,
              textCapitalization: TextCapitalization.words,
              onChanged: cubit.atualizarNome,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _cpfController,
              label: 'CPF',
              hint: '000.000.000-00',
              icon: Icons.badge_outlined,
              enabled: !isProcessando,
              keyboardType: TextInputType.number,
              inputFormatters: [CpfInputFormatter()],
              onChanged: cubit.atualizarCpf,
            ),
          ],
        );

      case 1:
        return Column(
          children: [
            _buildTextField(
              controller: _emailController,
              label: 'E-MAIL',
              hint: 'morador@email.com',
              icon: Icons.email_outlined,
              enabled: !isProcessando,
              keyboardType: TextInputType.emailAddress,
              onChanged: cubit.atualizarEmail,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _telefoneController,
              label: 'TELEFONE / WHATSAPP',
              hint: '(00) 00000-0000',
              icon: Icons.phone_outlined,
              enabled: !isProcessando,
              keyboardType: TextInputType.phone,
              inputFormatters: [TelefoneInputFormatter()],
              onChanged: cubit.atualizarTelefone,
            ),
          ],
        );

      case 2:
        final isBuscandoCep = state.status == RegistrationStatus.cepSearching;
        return Column(
          children: [
            _buildTextField(
              controller: _cepController,
              label: 'CEP',
              hint: '00000-000',
              icon: Icons.location_on_outlined,
              enabled: !isProcessando,
              keyboardType: TextInputType.number,
              inputFormatters: [CepInputFormatter()],
              suffixIcon: isBuscandoCep
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : null,
              onChanged: cubit.buscarCep,
            ),
            const SizedBox(height: 14),
            _buildTextField(
              controller: _logradouroController,
              label: 'LOGRADOURO / RUA',
              hint: 'Rua das Flores',
              icon: Icons.home_outlined,
              enabled: !isProcessando,
              onChanged: cubit.atualizarLogradouro,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: _buildTextField(
                    controller: _numeroController,
                    label: 'NÚMERO',
                    hint: '123',
                    icon: Icons.pin_outlined,
                    enabled: !isProcessando,
                    keyboardType: TextInputType.text,
                    onChanged: cubit.atualizarNumero,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: _buildTextField(
                    controller: _complementoController,
                    label: 'COMPLEMENTO (OPCIONAL)',
                    hint: 'Apto 42 / Bloco B',
                    icon: Icons.info_outline_rounded,
                    enabled: !isProcessando,
                    onChanged: cubit.atualizarComplemento,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildTextField(
              controller: _bairroController,
              label: 'BAIRRO',
              hint: 'Centro',
              icon: Icons.location_city_outlined,
              enabled: !isProcessando,
              onChanged: cubit.atualizarBairro,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: _buildTextField(
                    controller: _cidadeController,
                    label: 'CIDADE',
                    hint: 'São Paulo',
                    icon: Icons.map_outlined,
                    enabled: !isProcessando,
                    onChanged: cubit.atualizarCidade,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: _buildTextField(
                    controller: _ufController,
                    label: 'ESTADO (UF)',
                    hint: 'SP',
                    icon: Icons.flag_outlined,
                    enabled: !isProcessando,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: cubit.atualizarUf,
                  ),
                ),
              ],
            ),
          ],
        );

      case 3:
      default:
        return Column(
          children: [
            _buildTextField(
              controller: _senhaController,
              label: 'SENHA DE ACESSO',
              hint: '••••••••',
              icon: Icons.lock_outline_rounded,
              enabled: !isProcessando,
              obscureText: _ocultarSenha,
              suffixIcon: IconButton(
                icon: Icon(
                  _ocultarSenha ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: AppColors.navy,
                ),
                onPressed: () => setState(() => _ocultarSenha = !_ocultarSenha),
              ),
              onChanged: cubit.atualizarSenha,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _confirmacaoSenhaController,
              label: 'CONFIRMAR SENHA',
              hint: '••••••••',
              icon: Icons.lock_reset_rounded,
              enabled: !isProcessando,
              obscureText: _ocultarConfirmacao,
              suffixIcon: IconButton(
                icon: Icon(
                  _ocultarConfirmacao ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: AppColors.navy,
                ),
                onPressed: () => setState(() => _ocultarConfirmacao = !_ocultarConfirmacao),
              ),
              onChanged: cubit.atualizarConfirmacaoSenha,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.borderLight.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.security_rounded,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Sua senha deve conter no mínimo 6 caracteres para proteger sua conta e seus dados.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textDark.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool enabled = true,
    bool obscureText = false,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
            color: enabled ? AppColors.navy : AppColors.borderMedium,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          style: const TextStyle(
            color: AppColors.textDark,
            fontSize: 14.5,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: AppColors.borderMedium,
              fontSize: 13.5,
            ),
            prefixIcon: Icon(
              icon,
              color: enabled ? AppColors.primary : AppColors.borderMedium,
              size: 20,
            ),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: enabled
                ? AppColors.background
                : AppColors.background.withValues(alpha: 0.5),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.borderLight.withValues(alpha: 0.8),
                width: 1.2,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.borderLight.withValues(alpha: 0.8),
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 2.0,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.borderLight.withValues(alpha: 0.4),
                width: 1.0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNavigationButtons(BuildContext context, RegistrationState state) {
    final cubit = context.read<RegistrationCubit>();
    final isProcessando = state.status == RegistrationStatus.loading;
    final isUltimaEtapa = state.currentStep == 3;

    return Row(
      children: [
        if (state.currentStep > 0) ...[
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 50,
              child: OutlinedButton(
                onPressed: isProcessando ? null : cubit.voltarEtapa,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  side: BorderSide(
                    color: AppColors.borderLight.withValues(alpha: 0.8),
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'VOLTAR',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: isProcessando ? null : cubit.avancarEtapa,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: isProcessando ? 0 : 2,
                shadowColor: AppColors.primary.withValues(alpha: 0.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: isProcessando
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      isUltimaEtapa ? 'FINALIZAR CADASTRO' : 'CONTINUAR',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
