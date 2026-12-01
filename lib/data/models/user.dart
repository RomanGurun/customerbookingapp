import 'package:equatable/equatable.dart';

import 'json_helpers.dart';

class User extends Equatable {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: stringOf(json, 'id', fallback: 'unknown'),
      name: stringOf(json, 'name', fallback: 'Customer'),
      email: stringOf(json, 'email'),
      role: stringOf(json, 'role', fallback: 'CUSTOMER').toUpperCase(),
    );
  }

  final String id;
  final String name;
  final String email;
  final String role;

  bool get isStaff => role == 'ADMIN' || role == 'STAFF';

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
      };

  @override
  List<Object?> get props => [id, name, email, role];
}
