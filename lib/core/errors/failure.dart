import 'package:equatable/equatable.dart';

/// Typed application error. UI code switches on [code], never on raw messages.
sealed class Failure extends Equatable {
  const Failure(this.code, this.message);

  final String code;
  final String message;

  factory Failure.fromCode(String code, String message) {
    return switch (code) {
      'VALIDATION_ERROR' => ValidationFailure(message),
      'UNAUTHORIZED' => UnauthorizedFailure(message),
      'FORBIDDEN' => ForbiddenFailure(message),
      'NOT_FOUND' => NotFoundFailure(message),
      'CONFLICT' => ConflictFailure(message),
      'NETWORK_ERROR' => NetworkFailure(message),
      'CACHE_ERROR' => CacheFailure(message),
      'PERMISSION_DENIED' => PermissionFailure(code, message),
      'LOCATION_UNAVAILABLE' => PermissionFailure(code, message),
      'KEYCHAIN_ERROR' => PlatformFailure(code, message),
      'NOTIFICATION_DENIED' => PlatformFailure(code, message),
      _ => PlatformFailure(code, message),
    };
  }

  @override
  List<Object?> get props => [code, message];

  @override
  String toString() => '$code: $message';
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message) : super('VALIDATION_ERROR');
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure(super.message) : super('UNAUTHORIZED');
}

class ForbiddenFailure extends Failure {
  const ForbiddenFailure(super.message) : super('FORBIDDEN');
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message) : super('NOT_FOUND');
}

class ConflictFailure extends Failure {
  const ConflictFailure(super.message) : super('CONFLICT');
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message) : super('NETWORK_ERROR');
}

class CacheFailure extends Failure {
  const CacheFailure(super.message) : super('CACHE_ERROR');
}

class PermissionFailure extends Failure {
  const PermissionFailure(super.code, super.message);
}

class ServerFailure extends Failure {
  const ServerFailure(super.message) : super('SERVER_ERROR');
}

class PlatformFailure extends Failure {
  const PlatformFailure(super.code, super.message);
}
