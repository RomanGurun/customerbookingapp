import 'package:equatable/equatable.dart';

import '../../data/models/user.dart';

enum SessionStatus { unknown, authenticated, unauthenticated, submitting }

class SessionState extends Equatable {
  const SessionState({
    required this.status,
    this.user,
    this.message = '',
    this.offline = false,
  });

  final SessionStatus status;
  final User? user;
  final String message;
  final bool offline;

  bool get isAuthenticated => status == SessionStatus.authenticated;

  SessionState copyWith({
    SessionStatus? status,
    User? user,
    String? message,
    bool? offline,
  }) {
    return SessionState(
      status: status ?? this.status,
      user: user ?? this.user,
      message: message ?? this.message,
      offline: offline ?? this.offline,
    );
  }

  @override
  List<Object?> get props => [status, user, message, offline];
}
