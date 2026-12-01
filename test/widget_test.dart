import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/auth/unauthorized_bus.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';
import 'package:customer_booking/state/session/session_cubit.dart';
import 'package:customer_booking/ui/auth/login_page.dart';

void main() {
  testWidgets('login form shows validation errors on empty submit',
      (tester) async {
    final tokenStore = SecureTokenStore(enablePlatform: false);
    final realtime = MockRealtimeClient();
    final repository = MockRepository(
      tokenStore: tokenStore,
      realtime: realtime,
      latency: Duration.zero,
    );
    final cubit = SessionCubit(
      repository: repository,
      tokenStore: tokenStore,
      cache: null,
      unauthorizedBus: UnauthorizedBus(),
    );
    addTearDown(() async {
      await cubit.close();
      realtime.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<SessionCubit>.value(
          value: cubit,
          child: const LoginPage(),
        ),
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
  });
}
