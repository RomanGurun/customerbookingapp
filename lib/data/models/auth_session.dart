import 'package:equatable/equatable.dart';

import 'json_helpers.dart';
import 'user.dart';

class AuthSession extends Equatable {
  const AuthSession({
    required this.user,
    required this.token,
    required this.expiresIn,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      user: User.fromJson(mapOf(json['user'])),
      token: stringOf(json, 'access_token'),
      expiresIn: intOf(json, 'expires_in', fallback: 3600),
    );
  }

  final User user;
  final String token;
  final int expiresIn;

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'access_token': token,
        'expires_in': expiresIn,
      };

  @override
  List<Object?> get props => [user, token, expiresIn];
}
