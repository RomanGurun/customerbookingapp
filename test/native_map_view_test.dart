import 'dart:convert';

import 'package:customer_booking/ui/common/native_map_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryTileProvider extends TileProvider {
  static final Uint8List _transparentPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_transparentPng);
}

void main() {
  testWidgets(
      'Android NativeMapView renders interactive FlutterMap and taps pin',
      (tester) async {
    expect(defaultTargetPlatform, TargetPlatform.android);

    String? tappedId;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NativeMapView(
            lat: 51.5072,
            lng: -0.1276,
            userLat: 51.5072,
            userLng: -0.1276,
            tileProvider: _MemoryTileProvider(),
            pins: const [
              NativeMapPin(
                id: 's1',
                name: 'Deep cleaning Provider',
                subtitle: 'Deep cleaning',
                lat: 51.5072,
                lng: -0.1276,
              ),
            ],
            onPinTap: (id) => tappedId = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byIcon(Icons.location_pin), findsOneWidget);

    await tester.tap(find.byIcon(Icons.location_pin));
    await tester.pumpAndSettle();

    expect(find.text('Deep cleaning Provider'), findsOneWidget);
    expect(find.text('Deep cleaning'), findsOneWidget);

    await tester.tap(find.text('Deep cleaning Provider'));
    await tester.pumpAndSettle();

    expect(tappedId, 's1');
  });
}
