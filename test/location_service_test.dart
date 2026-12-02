import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/data/native/location_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.serveeasy/location');
  const updates = EventChannel('com.serveeasy/location_updates');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'currentLocation') {
        return <num>[51.5072, -0.1276];
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(updates, null);
  });

  test('parses native coordinates', () async {
    final service = LocationService(channel: channel, enablePlatform: true);

    final coords = await service.current();

    expect(coords, isNotNull);
    expect(coords!.lat, 51.5072);
    expect(coords.lng, -0.1276);
  });

  test('falls back when permission is denied', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'PERMISSION_DENIED',
        message: 'Location access is disabled',
      );
    });
    final service = LocationService(channel: channel, enablePlatform: true);

    final coords = await service.current();

    expect(coords, LocationService.fallback);
  });

  test('streams updates from the native event channel', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      updates,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          sink.success(<num>[51.51, -0.12]);
        },
      ),
    );
    final service = LocationService(
      channel: channel,
      updatesChannel: updates,
      enablePlatform: true,
    );

    final coords = await service.watch().first;

    expect(coords.lat, 51.51);
    expect(coords.lng, -0.12);
  });
}
