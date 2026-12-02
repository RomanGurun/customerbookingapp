import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/connectivity/connectivity_service.dart';
import 'package:customer_booking/data/native/location_service.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';
import 'package:customer_booking/state/connectivity/connectivity_cubit.dart';
import 'package:customer_booking/ui/services/service_detail_page.dart';
import 'package:customer_booking/ui/services/service_list_page.dart';

class _TestConnectivityCubit extends ConnectivityCubit {
  _TestConnectivityCubit() : super(ConnectivityService());

  void setOnline(bool online) => emit(online);
}

void main() {
  testWidgets('phone list pushes the service detail page', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('detail route')),
        ),
        home: RepositoryProvider<Repository>(
          create: (_) => repository,
          child: RepositoryProvider<LocationService>(
            create: (_) => LocationService(enablePlatform: false),
            child: BlocProvider<ConnectivityCubit>(
              create: (_) => ConnectivityCubit(ConnectivityService()),
              child: const ServiceListPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deep cleaning'));
    await tester.pumpAndSettle();

    expect(find.text('detail route'), findsOneWidget);
  });

  testWidgets('split view updates detail pane when switching services',
      (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<Repository>.value(
          value: repository,
          child: RepositoryProvider<LocationService>(
            create: (_) => LocationService(enablePlatform: false),
            child: BlocProvider<ConnectivityCubit>(
              create: (_) => _TestConnectivityCubit(),
              child: const ServiceListPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deep cleaning'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ServiceDetailView),
        matching: find.text('Deep cleaning Provider'),
      ),
      findsWidgets,
    );

    await tester.tap(find.text('AC repair'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ServiceDetailView),
        matching: find.text('AC repair Provider'),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: find.byType(ServiceDetailView),
        matching: find.text('Deep cleaning Provider'),
      ),
      findsNothing,
    );
  });

  testWidgets('price range filter narrows the displayed services',
      (tester) async {
    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<Repository>.value(
          value: repository,
          child: RepositoryProvider<LocationService>(
            create: (_) => LocationService(enablePlatform: false),
            child: BlocProvider<ConnectivityCubit>(
              create: (_) => _TestConnectivityCubit(),
              child: const ServiceListPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Any price'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Under £100').last);
    await tester.pumpAndSettle();

    expect(find.text('Hair styling'), findsOneWidget);
    expect(find.text('Grocery delivery'), findsOneWidget);
    expect(find.text('Deep cleaning'), findsNothing);
  });
}
