import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/data/native/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ensurePermission prompts when status is notDetermined', () async {
    const channel = MethodChannel('test.notifications.ensure');
    final calls = <String>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'getStatus') return 'notDetermined';
      if (call.method == 'requestPermission') return true;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = NotificationService(channel: channel, enablePlatform: true);
    final result = await service.ensurePermission();

    expect(result, NotificationPermission.authorized);
    expect(calls, ['getStatus', 'requestPermission']);
  });

  test('ensurePermission skips prompt when already authorized', () async {
    const channel = MethodChannel('test.notifications.authorized');
    final calls = <String>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'getStatus') return 'authorized';
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = NotificationService(channel: channel, enablePlatform: true);
    final result = await service.ensurePermission();

    expect(result, NotificationPermission.authorized);
    expect(calls, ['getStatus']);
  });

  test('showBookingNotification sends expected payload and deep link',
      () async {
    const channel = MethodChannel('test.notifications.show');
    MethodCall? captured;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      captured = call;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = NotificationService(channel: channel, enablePlatform: true);
    await service.showBookingNotification(
      bookingId: 'b2',
      title: 'Booking confirmed',
      body: 'Your AC repair booking (#b2) is now confirmed.',
      delay: const Duration(seconds: 5),
    );

    expect(captured?.method, 'showNotification');
    final args = Map<String, dynamic>.from(captured!.arguments as Map);
    expect(args['booking_id'], 'b2');
    expect(args['title'], 'Booking confirmed');
    expect(args['deep_link'], 'serveeasy://bookings/b2');
    expect(args['delay_seconds'], 5);
  });
}
