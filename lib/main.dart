import 'package:flutter/material.dart';

import 'app.dart';
import 'core/auth/unauthorized_bus.dart';
import 'core/config/env_config.dart';
import 'core/connectivity/connectivity_service.dart';
import 'data/local/hive_cache.dart';
import 'data/native/location_service.dart';
import 'data/native/native_events.dart';
import 'data/native/notification_service.dart';
import 'data/remote/repository_factory.dart';
import 'data/secure_token_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final env = EnvConfig.fromEnvironment();
  final cache = await HiveCache.init();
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
}
