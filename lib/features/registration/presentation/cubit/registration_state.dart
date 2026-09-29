import 'package:equatable/equatable.dart';

import '../../../../utils/input_formatters.dart';

enum RegistrationStatus {
  initial,
  loading,
  cepSearching,
  success,
  failure,
}

class RegistrationState extends Equatable {
  final int currentStep; // 0: Pessoal, 1: Contato, 2: Endereço, 3: Segurança
  final RegistrationStatus status;

  // Etapa 1: Dados Pessoais
  final String nomeCompleto;
  final String cpf;

  // Etapa 2: Contatos
  final String email;
  final String telefone;

  // Etapa 3: Endereço
  final String cep;
  final String logradouro;
  final String bairro;
  final String cidade;
  final String uf;
  final String numero;
  final String complemento;

  // Etapa 4: Segurança
  final String senha;
  final String confirmacaoSenha;

  // Feedback
  final String? errorMessage;
  final String? cepErrorMessage;

  const RegistrationState({
    this.currentStep = 0,
    this.status = RegistrationStatus.initial,
    this.nomeCompleto = '',
    this.cpf = '',
    this.email = '',
    this.telefone = '',
    this.cep = '',
    this.logradouro = '',
    this.bairro = '',
    this.cidade = '',
    this.uf = '',
    this.numero = '',
    this.complemento = '',
    this.senha = '',
    this.confirmacaoSenha = '',
    this.errorMessage,
    this.cepErrorMessage,
  });

  bool get isEtapa1Valida {
    final partes = nomeCompleto.trim().split(' ').where((p) => p.isNotEmpty);
    final nomeValido = partes.length >= 2 && nomeCompleto.trim().length >= 5;
    final cpfValido = CpfValidator.isValid(cpf);
    return nomeValido && cpfValido;
  }

  bool get isEtapa2Valida {
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    final emailValido = emailRegex.hasMatch(email.trim());
    final digitosTelefone = telefone.replaceAll(RegExp(r'\D'), '');
    final telefoneValido = digitosTelefone.length >= 10 && digitosTelefone.length <= 11;
    return emailValido && telefoneValido;
  }

  bool get isEtapa3Valida {
    final digitosCep = cep.replaceAll(RegExp(r'\D'), '');
    return digitosCep.length == 8 &&
        logradouro.trim().isNotEmpty &&
        bairro.trim().isNotEmpty &&
        cidade.trim().isNotEmpty &&
        uf.trim().isNotEmpty &&
        numero.trim().isNotEmpty;
  }

  bool get isEtapa4Valida {
    return senha.length >= 6 &&
        confirmacaoSenha.isNotEmpty &&
        senha == confirmacaoSenha;
  }

  RegistrationState copyWith({
    int? currentStep,
    RegistrationStatus? status,
    String? nomeCompleto,
    String? cpf,
    String? email,
    String? telefone,
    String? cep,
    String? logradouro,
    String? bairro,
    String? cidade,
    String? uf,
    String? numero,
    String? complemento,
    String? senha,
    String? confirmacaoSenha,
    String? errorMessage,
    String? cepErrorMessage,
    bool clearErrors = false,
  }) {
    return RegistrationState(
      currentStep: currentStep ?? this.currentStep,
      status: status ?? this.status,
      nomeCompleto: nomeCompleto ?? this.nomeCompleto,
      cpf: cpf ?? this.cpf,
      email: email ?? this.email,
      telefone: telefone ?? this.telefone,
      cep: cep ?? this.cep,
      logradouro: logradouro ?? this.logradouro,
      bairro: bairro ?? this.bairro,
      cidade: cidade ?? this.cidade,
      uf: uf ?? this.uf,
      numero: numero ?? this.numero,
      complemento: complemento ?? this.complemento,
      senha: senha ?? this.senha,
      confirmacaoSenha: confirmacaoSenha ?? this.confirmacaoSenha,
      errorMessage: clearErrors ? null : (errorMessage ?? this.errorMessage),
      cepErrorMessage: clearErrors ? null : (cepErrorMessage ?? this.cepErrorMessage),
    );
  }

  @override
  List<Object?> get props => [
        currentStep,
        status,
        nomeCompleto,
        cpf,
        email,
        telefone,
        cep,
        logradouro,
        bairro,
        cidade,
        uf,
        numero,
        complemento,
        senha,
        confirmacaoSenha,
        errorMessage,
        cepErrorMessage,
      ];
}
