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
  final bool isNewUser;

  const AuthSuccess({
    required this.email,
    required this.userId,
    this.isNewUser = false,
  });

  @override
  List<Object?> get props => [email, userId, isNewUser];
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
