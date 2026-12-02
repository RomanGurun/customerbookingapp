import 'dart:async';

import 'package:dio/dio.dart';

import '../../core/config/env_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/auth_interceptor.dart';
import '../local/hive_cache.dart';
import '../realtime/realtime_client.dart';
import '../repository.dart';
import '../secure_token_store.dart';
import 'api_repository.dart';
import 'mock/mock_repository.dart';

class RepositoryFactory {
  RepositoryFactory({
    required this.env,
    required this.tokenStore,
    this.cache,
    this.onUnauthorized,
    this.connectivityStream,
  });

  final EnvConfig env;
  final SecureTokenStore tokenStore;
  final HiveCache? cache;
  final void Function()? onUnauthorized;
  final Stream<bool>? connectivityStream;

  Future<Repository> build() async {
    if (env.useMock) {
      final realtime = MockRealtimeClient();
      await realtime.connect();
      return MockRepository(
        tokenStore: tokenStore,
        realtime: realtime,
        cache: cache,
      );
    }

    final dio = Dio(
      BaseOptions(
        baseUrl: env.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    dio.interceptors.add(
      AuthInterceptor(tokenStore, onUnauthorized: onUnauthorized),
    );

    final realtime = WebSocketRealtimeClient(
      env.wsUrl,
      connectivityStream: connectivityStream,
    );
    unawaited(realtime.connect());
    return ApiRepository(
      api: ApiClient(dio: dio),
      tokenStore: tokenStore,
      realtime: realtime,
      cache: cache,
    );
  }
}
