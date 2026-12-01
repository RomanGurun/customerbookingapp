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
  const ValidationFailure(String message) : super('VALIDATION_ERROR', message);
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure(String message) : super('UNAUTHORIZED', message);
}

class ForbiddenFailure extends Failure {
  const ForbiddenFailure(String message) : super('FORBIDDEN', message);
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(String message) : super('NOT_FOUND', message);
}

class ConflictFailure extends Failure {
  const ConflictFailure(String message) : super('CONFLICT', message);
}

class NetworkFailure extends Failure {
  const NetworkFailure(String message) : super('NETWORK_ERROR', message);
}

class CacheFailure extends Failure {
  const CacheFailure(String message) : super('CACHE_ERROR', message);
}

class ServerFailure extends Failure {
  const ServerFailure(String message) : super('SERVER_ERROR', message);
}

class PermissionFailure extends Failure {
  const PermissionFailure(super.code, super.message);
}

class PlatformFailure extends Failure {
  const PlatformFailure(super.code, super.message);
}
