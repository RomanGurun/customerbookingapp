import 'package:dio/dio.dart';

import '../errors/failure.dart';
import '../logger/app_logger.dart';

/// Thin wrapper around Dio so repositories do not depend on Dio exceptions.
class ApiClient {
  ApiClient({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) {
    return _run(
      () => _dio.get<dynamic>(path, queryParameters: queryParameters),
    );
  }

  Future<dynamic> post(String path, {Object? data}) {
    return _run(() => _dio.post<dynamic>(path, data: data));
  }

  Future<dynamic> patch(String path, {Object? data}) {
    return _run(() => _dio.patch<dynamic>(path, data: data));
  }

  Future<dynamic> _run(Future<Response<dynamic>> Function() call) async {
    try {
      final response = await call();
      return response.data;
    } on DioException catch (error, stackTrace) {
      AppLogger.instance.debug(
        'HTTP ${error.response?.statusCode ?? 'no-response'} '
        '${error.requestOptions.method} ${error.requestOptions.path}',
        tag: 'api',
      );
      AppLogger.instance.debug('stack=$stackTrace', tag: 'api');
      throw mapDioError(error);
    }
  }
}

Failure mapDioError(DioException error) {
  final status = error.response?.statusCode;
  final data = error.response?.data;
  String? serverMessage;
  if (data is Map<String, dynamic>) {
    serverMessage = data['message'] as String?;
  }
  final message = serverMessage ?? error.message ?? 'Request failed';

  return switch (status) {
    400 => ValidationFailure(message),
    401 => UnauthorizedFailure('Session expired. Please sign in again.'),
    403 => ForbiddenFailure('You do not have access to this resource.'),
    404 => NotFoundFailure('The requested resource was not found.'),
    409 => ConflictFailure(message),
    500 || 502 || 503 => const ServerFailure('Server error. Please retry.'),
    null => NetworkFailure('No network connection. Showing cached data.'),
    _ => Failure.fromCode('HTTP_$status', message),
  };
}

class ServerFailure extends Failure {
  const ServerFailure(super.message) : super('SERVER_ERROR');
}
