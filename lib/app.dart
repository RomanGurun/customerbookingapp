import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/auth/unauthorized_bus.dart';
import 'core/connectivity/connectivity_service.dart';
import 'data/local/hive_cache.dart';
import 'data/native/location_service.dart';
import 'data/native/native_events.dart';
import 'data/native/notification_service.dart';
import 'data/repository.dart';
import 'data/secure_token_store.dart';
import 'state/connectivity/connectivity_cubit.dart';
import 'state/session/session_cubit.dart';
import 'state/session/session_state.dart';
import 'ui/auth/login_page.dart';
import 'ui/auth/register_page.dart';
import 'ui/bookings/booking_create_page.dart';
import 'ui/bookings/booking_detail_page.dart';
import 'ui/common/app_brand.dart';
import 'ui/common/app_theme.dart';
import 'ui/common/native_event_coordinator.dart';
import 'ui/home/home_page.dart';
import 'ui/profile/profile_page.dart';
import 'ui/services/nearby_page.dart';
import 'ui/services/service_detail_page.dart';
import 'ui/splash/splash_page.dart';

class ServeEasyApp extends StatelessWidget {
  ServeEasyApp({
    super.key,
    required this.repository,
    required this.cache,
    required this.tokenStore,
    required this.connectivity,
    required this.unauthorizedBus,
    required this.location,
    required this.nativeEvents,
    required this.notifications,
  });

  final Repository repository;
  final HiveCache? cache;
  final SecureTokenStore tokenStore;
  final ConnectivityService connectivity;
  final UnauthorizedBus unauthorizedBus;
  final LocationService location;
  final NativeEventBridge nativeEvents;
  final NotificationService notifications;

  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final _RouteTracker _routeTracker = _RouteTracker();

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<Repository>.value(value: repository),
        RepositoryProvider<SecureTokenStore>.value(value: tokenStore),
        RepositoryProvider<ConnectivityService>.value(value: connectivity),
        RepositoryProvider<LocationService>.value(value: location),
        RepositoryProvider<NativeEventBridge>.value(value: nativeEvents),
        RepositoryProvider<NotificationService>.value(value: notifications),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ConnectivityCubit>(
            create: (_) => ConnectivityCubit(connectivity)..start(),
          ),
          BlocProvider<SessionCubit>(
            create: (_) => SessionCubit(
              repository: repository,
              tokenStore: tokenStore,
              cache: cache,
              unauthorizedBus: unauthorizedBus,
            )..checkSession(),
          ),
        ],
        child: BlocListener<SessionCubit, SessionState>(
          listenWhen: (previous, current) =>
              previous.isAuthenticated &&
              current.status == SessionStatus.unauthenticated,
          listener: (context, state) {
            _navigatorKey.currentState
                ?.pushNamedAndRemoveUntil('/login', (_) => false);
          },
          child: NativeEventCoordinator(
            bridge: nativeEvents,
            navigatorKey: _navigatorKey,
            currentRouteName: () => _routeTracker.currentName,
            child: MaterialApp(
              navigatorKey: _navigatorKey,
              navigatorObservers: [_routeTracker],
              title: AppBrand.name,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: ThemeMode.system,
              initialRoute: '/',
              onGenerateRoute: _onGenerateRoute,
            ),
          ),
        ),
      ),
    );
  }
}

Route<dynamic> _onGenerateRoute(RouteSettings settings) {
  final uri = Uri.parse(settings.name ?? '/');
  final segments = uri.pathSegments;

  Widget page;
  if (segments.isEmpty) {
    page = const SplashPage();
  } else {
    switch (segments.first) {
      case 'login':
        page = const LoginPage();
      case 'register':
        page = const RegisterPage();
      case 'home':
        final tab = settings.arguments is int ? settings.arguments as int : 0;
        page = HomePage(initialIndex: tab);
      case 'nearby':
        page = const NearbyPage();
      case 'profile':
        page = const ProfilePage();
      case 'services' when segments.length == 2:
        page = ServiceDetailPage(serviceId: segments[1]);
      case 'bookings':
        if (segments.length == 2 && segments[1] == 'create') {
          page = BookingCreatePage(
            args: (settings.arguments as Map?)?.cast<String, dynamic>() ??
                <String, dynamic>{},
          );
        } else if (segments.length == 2) {
          page = BookingDetailPage(bookingId: segments[1]);
        } else {
          page = const HomePage();
        }
      default:
        page = const SplashPage();
    }
  }

  return MaterialPageRoute<dynamic>(
    settings: settings,
    builder: (_) => page,
  );
}

class _RouteTracker extends NavigatorObserver {
  String? currentName;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentName = route.settings.name;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentName = previousRoute?.settings.name;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    currentName = newRoute?.settings.name;
  }
}
