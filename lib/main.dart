import 'package:flutter/material.dart';

import 'app.dart';
import 'core/auth/unauthorized_bus.dart';
import 'core/config/env_config.dart';
import 'core/connectivity/connectivity_service.dart';
import 'core/logger/app_logger.dart';
import 'data/local/hive_cache.dart';
import 'data/native/location_service.dart';
import 'data/native/native_events.dart';
import 'data/native/notification_service.dart';
import 'data/remote/repository_factory.dart';
import 'data/secure_token_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final env = EnvConfig.fromEnvironment();
    HiveCache? cache;
    try {
      cache = await HiveCache.init();
    } on Object catch (error) {
      AppLogger.instance.warning(
        'Local cache init failed, continuing without cache: $error',
        tag: 'cache',
      );
    }

    final tokenStore = SecureTokenStore();
    final unauthorizedBus = UnauthorizedBus();
    final connectivity = ConnectivityService();
    final location = LocationService();
    final nativeEvents = NativeEventBridge();
    final notifications = NotificationService();
    final repository = await RepositoryFactory(
      env: env,
      tokenStore: tokenStore,
      cache: cache,
      onUnauthorized: unauthorizedBus.fire,
      connectivityStream: connectivity.onConnectionChanged,
    ).build();

    runApp(
      ServeEasyApp(
        repository: repository,
        cache: cache,
        tokenStore: tokenStore,
        connectivity: connectivity,
        unauthorizedBus: unauthorizedBus,
        location: location,
        nativeEvents: nativeEvents,
        notifications: notifications,
      ),
    );
  } on Object catch (error, stackTrace) {
    AppLogger.instance.error('App startup failed: $error', tag: 'startup');
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Startup failed: $error',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
