import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../services/auth_service.dart';
import '../../../../services/cep_service.dart';
import 'registration_state.dart';

/// Cubit responsável por orquestrar o formulário Multi-Step de cadastro de motoristas.
class RegistrationCubit extends Cubit<RegistrationState> {
  int _cepGeneration = 0;
  final FirebaseAuth? _customAuth;
  final FirebaseFirestore? _customFirestore;
  final CepService _cepService;

  RegistrationCubit({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    CepService? cepService,
  }) : _customAuth = auth,
       _customFirestore = firestore,
       _cepService = cepService ?? CepService(),
       super(const RegistrationState());

  FirebaseAuth get _auth => _customAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  void atualizarNome(String nome) {
    emit(state.copyWith(nomeCompleto: nome, clearErrors: true));
  }

  void atualizarCpf(String cpf) {
    emit(state.copyWith(cpf: cpf, clearErrors: true));
  }

  void atualizarEmail(String email) {
    emit(state.copyWith(email: email, clearErrors: true));
  }

  void atualizarTelefone(String telefone) {
    emit(state.copyWith(telefone: telefone, clearErrors: true));
  }

  void atualizarNumero(String numero) {
    emit(state.copyWith(numero: numero, clearErrors: true));
  }

  void atualizarComplemento(String complemento) {
    emit(state.copyWith(complemento: complemento));
  }

  void atualizarLogradouro(String logradouro) {
    emit(state.copyWith(logradouro: logradouro));
  }

  void atualizarBairro(String bairro) {
    emit(state.copyWith(bairro: bairro));
  }

  void atualizarCidade(String cidade) {
    emit(state.copyWith(cidade: cidade));
  }

  void atualizarUf(String uf) {
    emit(state.copyWith(uf: uf));
  }

  void atualizarSenha(String senha) {
    emit(state.copyWith(senha: senha, clearErrors: true));
  }

  void atualizarConfirmacaoSenha(String confirmacao) {
    emit(state.copyWith(confirmacaoSenha: confirmacao, clearErrors: true));
  }

  /// Consulta assíncrona de CEP com autopreenchimento imediato de endereço
  Future<void> buscarCep(String cepDigitado) async {
    final generation = ++_cepGeneration;
    emit(state.copyWith(cep: cepDigitado, clearErrors: true));

    final digitos = cepDigitado.replaceAll(RegExp(r'\D'), '');
    if (digitos.length != 8) return;

    emit(
      state.copyWith(
        status: RegistrationStatus.cepSearching,
        cepErrorMessage: null,
      ),
    );

    try {
      final endereco = await _cepService.consultarCep(digitos);
      if (isClosed || generation != _cepGeneration) return;

      if (endereco != null) {
        emit(
          state.copyWith(
            status: RegistrationStatus.initial,
            logradouro: endereco.logradouro,
            bairro: endereco.bairro,
            cidade: endereco.cidade,
            uf: endereco.uf,
            cepErrorMessage: null,
          ),
        );
      } else {
        emit(
          state.copyWith(
            status: RegistrationStatus.initial,
            cepErrorMessage:
                'CEP não encontrado. Preencha o endereço manualmente.',
          ),
        );
      }
    } catch (_) {
      if (isClosed || generation != _cepGeneration) return;
      emit(
        state.copyWith(
          status: RegistrationStatus.initial,
          cepErrorMessage:
              'Não foi possível consultar o CEP. Preencha manualmente.',
        ),
      );
    }
  }

  /// Valida a etapa atual e avança para a próxima
  void avancarEtapa() {
    switch (state.currentStep) {
      case 0:
        if (!state.isEtapa1Valida) {
          emit(
            state.copyWith(
              errorMessage:
                  'Informe seu nome completo (nome e sobrenome) e um CPF válido.',
            ),
          );
          return;
        }
        emit(state.copyWith(currentStep: 1, clearErrors: true));
        break;

      case 1:
        if (!state.isEtapa2Valida) {
          emit(
            state.copyWith(
              errorMessage: 'Informe um e-mail válido e seu telefone.',
            ),
          );
          return;
        }
        emit(state.copyWith(currentStep: 2, clearErrors: true));
        break;

      case 2:
        if (!state.isEtapa3Valida) {
          emit(
            state.copyWith(
              errorMessage:
                  'Preencha o CEP, logradouro, bairro, cidade, UF e número.',
            ),
          );
          return;
        }
        emit(state.copyWith(currentStep: 3, clearErrors: true));
        break;

      case 3:
        submeterCadastro();
        break;
    }
  }

  /// Retrocede para a etapa anterior mantendo os dados intactos
  void voltarEtapa() {
    if (state.currentStep > 0) {
      emit(
        state.copyWith(currentStep: state.currentStep - 1, clearErrors: true),
      );
    }
  }

  /// Submete o payload completo consolidado ao Firebase Auth e Cloud Firestore
  Future<void> submeterCadastro() async {
    if (!state.isEtapa4Valida) {
      if (state.senha.length < 6) {
        emit(
          state.copyWith(
            errorMessage: 'A senha precisa ter no mínimo 6 caracteres.',
          ),
        );
        return;
      }
      if (state.senha != state.confirmacaoSenha) {
        emit(
          state.copyWith(errorMessage: 'As senhas informadas não coincidem.'),
        );
        return;
      }
    }

    emit(state.copyWith(status: RegistrationStatus.loading, clearErrors: true));

    User? usuarioCriado;
    try {
      // 1. Cria usuário no Firebase Auth
      final credencial = await _auth.createUserWithEmailAndPassword(
        email: state.email.trim(),
        password: state.senha,
      );

      final usuario = credencial.user;
      if (usuario == null) {
        throw Exception('Falha ao inicializar perfil de usuário.');
      }
      usuarioCriado = usuario;

      // 2. Grava payload completo estruturado no Cloud Firestore
      await _firestore.collection('usuarios').doc(usuario.uid).set({
        'uid': usuario.uid,
        'nome': state.nomeCompleto.trim(),
        'cpf': state.cpf.replaceAll(RegExp(r'\D'), ''),
        'email': state.email.trim().toLowerCase(),
        'telefone': state.telefone.trim(),
        'endereco': {
          'cep': state.cep.replaceAll(RegExp(r'\D'), ''),
          'logradouro': state.logradouro.trim(),
          'numero': state.numero.trim(),
          'complemento': state.complemento.trim(),
          'bairro': state.bairro.trim(),
          'cidade': state.cidade.trim(),
          'uf': state.uf.trim().toUpperCase(),
        },
        'tipo': 'cidadao',
        'status': 'ativo',
        'rotaAtualId': null,
        'criadoEm': FieldValue.serverTimestamp(),
      });

      emit(state.copyWith(status: RegistrationStatus.success));
    } on FirebaseAuthException catch (e) {
      emit(
        state.copyWith(
          status: RegistrationStatus.failure,
          errorMessage: AuthService.traduzirErroFirebase(e.code),
        ),
      );
    } catch (_) {
      if (usuarioCriado != null) {
        try {
          await usuarioCriado.delete();
        } catch (_) {
          try {
            await _auth.signOut();
          } catch (_) {
            // Mantém a falha original do cadastro como resultado principal.
          }
        }
      }
      emit(
        state.copyWith(
          status: RegistrationStatus.failure,
          errorMessage:
              'Não foi possível concluir o cadastro. Confira a conexão e tente novamente.',
        ),
      );
    }
  }
}
