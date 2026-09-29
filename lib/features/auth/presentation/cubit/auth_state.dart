import 'package:equatable/equatable.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  final String message;

  const AuthLoading({
    this.message = 'Processando autenticação...',
  });

  @override
  List<Object?> get props => [message];
}

class AuthSuccess extends AuthState {
  final String email;
  final String userId;
  final String tipoUsuario; // 'motorista' ou 'cidadao'
  final String? nome;
  final bool isNewUser;

  const AuthSuccess({
    required this.email,
    required this.userId,
    this.tipoUsuario = 'motorista',
    this.nome,
    this.isNewUser = false,
  });

  bool get isMotorista => tipoUsuario.toLowerCase() == 'motorista';
  bool get isCidadao => tipoUsuario.toLowerCase() == 'cidadao';

  @override
  List<Object?> get props => [email, userId, tipoUsuario, nome, isNewUser];
}

class AuthFailure extends AuthState {
  final String errorMessage;
  final String? errorCode;

  const AuthFailure({
    required this.errorMessage,
    this.errorCode,
  });

  @override
  List<Object?> get props => [errorMessage, errorCode];
}
