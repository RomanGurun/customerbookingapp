import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'app_theme.dart';

/// A single provider pin rendered by the native MapKit view.
class NativeMapPin {
  const NativeMapPin({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.subtitle,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
  final String? subtitle;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        if (subtitle != null) 'subtitle': subtitle,
      };
}

/// Embeds the Swift MKMapView on iOS (`com.serveeasy/map`) and an interactive
/// OpenStreetMap-backed `FlutterMap` on Android.
///
/// iOS continues using the native `UiKitView` module untouched; Android renders
/// interactive tiles and tappable provider markers with zero API key setup.
class NativeMapView extends StatefulWidget {
  const NativeMapView({
    super.key,
    required this.lat,
    required this.lng,
    this.userLat,
    this.userLng,
    this.pins = const <NativeMapPin>[],
    this.title,
    this.height = 220,
    this.onPinTap,
    this.tileProvider,
  });

  final double lat;
  final double lng;
  final double? userLat;
  final double? userLng;
  final List<NativeMapPin> pins;
  final String? title;
  final double height;
  final ValueChanged<String>? onPinTap;
  final TileProvider? tileProvider;

  @override
  State<NativeMapView> createState() => _NativeMapViewState();
}

class _NativeMapViewState extends State<NativeMapView> {
  MethodChannel? _channel;

  Map<String, dynamic> get _params => <String, dynamic>{
        'lat': widget.lat,
        'lng': widget.lng,
        'title': widget.title ?? 'ServeEasy provider',
        'providers': widget.pins.map((pin) => pin.toJson()).toList(),
      };

  String get _pinSignature =>
      widget.pins.map((pin) => '${pin.id}:${pin.lat}:${pin.lng}').join('|');

  @override
  void didUpdateWidget(covariant NativeMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pinSignature !=
        oldWidget.pins
            .map((pin) => '${pin.id}:${pin.lat}:${pin.lng}')
            .join('|')) {
      _pushPins();
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _onPlatformViewCreated(int id) {
    final channel = MethodChannel('com.serveeasy/map_$id');
    channel.setMethodCallHandler(_onCall);
    _channel = channel;
    _pushPins();
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'pinTapped') return;
    final arguments = call.arguments;
    if (arguments is! Map) return;
    final id = arguments['id']?.toString();
    if (id != null) widget.onPinTap?.call(id);
  }

  Future<void> _pushPins() async {
    try {
      await _channel?.invokeMethod<void>('updatePins', _params);
    } on MissingPluginException catch (_) {
      // The platform view is not mounted yet; creation params will apply.
    } on PlatformException catch (error) {
      debugPrint('Map pin update failed: ${error.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.pins.isEmpty
        ? 'Map showing one provider'
        : 'Map showing ${widget.pins.length} nearby providers';
    final Widget child;
    if (kIsWeb) {
      child = _PlaceholderMap(title: widget.title, pins: widget.pins);
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      child = UiKitView(
        viewType: 'com.serveeasy/map',
        creationParams: _params,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onPlatformViewCreated,
      );
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      child = _AndroidInteractiveMap(
        lat: widget.lat,
        lng: widget.lng,
        userLat: widget.userLat,
        userLng: widget.userLng,
        pins: widget.pins,
        title: widget.title,
        onPinTap: widget.onPinTap,
        tileProvider: widget.tileProvider,
      );
    } else {
      child = _PlaceholderMap(title: widget.title, pins: widget.pins);
    }

    return Semantics(
      label: label,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: child,
      ),
    );
  }
}

class _AndroidInteractiveMap extends StatefulWidget {
  const _AndroidInteractiveMap({
    required this.lat,
    required this.lng,
    required this.pins,
    this.userLat,
    this.userLng,
    this.title,
    this.onPinTap,
    this.tileProvider,
  });

  final double lat;
  final double lng;
  final double? userLat;
  final double? userLng;
  final List<NativeMapPin> pins;
  final String? title;
  final ValueChanged<String>? onPinTap;
  final TileProvider? tileProvider;

  @override
  State<_AndroidInteractiveMap> createState() => _AndroidInteractiveMapState();
}

class _AndroidInteractiveMapState extends State<_AndroidInteractiveMap> {
  final MapController _controller = MapController();
  late final TileProvider _tileProvider =
      widget.tileProvider ?? NetworkTileProvider(silenceExceptions: true);
  String? _selectedPinId;

  List<NativeMapPin> get _effectivePins => widget.pins.isNotEmpty
      ? widget.pins
      : <NativeMapPin>[
          NativeMapPin(
            id: 'provider',
            name: widget.title ?? 'ServeEasy provider',
            lat: widget.lat,
            lng: widget.lng,
          ),
        ];

  @override
  void didUpdateWidget(covariant _AndroidInteractiveMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lat != widget.lat || oldWidget.lng != widget.lng) {
      try {
        _controller.move(
          LatLng(widget.lat, widget.lng),
          _effectivePins.length > 1 ? 12.0 : 14.5,
        );
      } on Object catch (_) {
        // Controller may not be attached yet before the first frame.
      }
    }
  }

  @override
  void dispose() {
    if (widget.tileProvider == null) {
      _tileProvider.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  void _zoomBy(double delta) {
    try {
      final camera = _controller.camera;
      final nextZoom = (camera.zoom + delta).clamp(3.0, 18.0).toDouble();
      _controller.move(camera.center, nextZoom);
    } on Object catch (_) {
      // Ignore before initial layout.
    }
  }

  void _recenter() {
    try {
      _controller.move(
        LatLng(widget.lat, widget.lng),
        _effectivePins.length > 1 ? 12.0 : 14.5,
      );
    } on Object catch (_) {
      // Ignore before initial layout.
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pins = _effectivePins;
    final selectedPin = pins.cast<NativeMapPin?>().firstWhere(
          (pin) => pin?.id == _selectedPinId,
          orElse: () => null,
        );

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: LatLng(widget.lat, widget.lng),
            initialZoom: pins.length > 1 ? 12.0 : 14.5,
            minZoom: 3,
            maxZoom: 18,
            backgroundColor: scheme.surfaceContainerHighest,
            onTap: (_, __) {
              if (_selectedPinId != null) {
                setState(() => _selectedPinId = null);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.serve_easy',
              tileProvider: _tileProvider,
              errorTileCallback: (_, __, ___) {},
            ),
            MarkerLayer(
              markers: [
                if (widget.userLat != null && widget.userLng != null)
                  Marker(
                    point: LatLng(widget.userLat!, widget.userLng!),
                    width: 22,
                    height: 22,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x40000000),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final pin in pins)
                  Marker(
                    point: LatLng(pin.lat, pin.lng),
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () {
                        if (_selectedPinId == pin.id &&
                            widget.onPinTap != null) {
                          widget.onPinTap!(pin.id);
                        } else {
                          setState(() => _selectedPinId = pin.id);
                        }
                      },
                      child: Tooltip(
                        message: pin.name,
                        child: Icon(
                          Icons.location_pin,
                          size: pin.id == _selectedPinId ? 40 : 34,
                          color: pin.id == _selectedPinId
                              ? scheme.tertiary
                              : scheme.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          top: AppSpacing.sm,
          right: AppSpacing.sm,
          child: Column(
            children: [
              _MapControlButton(
                icon: Icons.add_rounded,
                label: 'Zoom in',
                onTap: () => _zoomBy(1),
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.remove_rounded,
                label: 'Zoom out',
                onTap: () => _zoomBy(-1),
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.my_location_rounded,
                label: 'Recenter map',
                onTap: _recenter,
              ),
            ],
          ),
        ),
        if (selectedPin != null)
          Positioned(
            left: AppSpacing.sm,
            right: 52,
            bottom: AppSpacing.sm,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(AppRadius.md),
              color: scheme.surface.withValues(alpha: 0.96),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: widget.onPinTap == null
                    ? null
                    : () => widget.onPinTap!(selectedPin.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selectedPin.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (selectedPin.subtitle != null &&
                                selectedPin.subtitle!.isNotEmpty)
                              Text(
                                selectedPin.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                      if (widget.onPinTap != null)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: scheme.primary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        elevation: 2,
        shape: const CircleBorder(),
        color: scheme.surface.withValues(alpha: 0.94),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 18, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

class _PlaceholderMap extends StatelessWidget {
  const _PlaceholderMap({this.title, required this.pins});

  final String? title;
  final List<NativeMapPin> pins;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.map_outlined, size: 40),
            const SizedBox(height: 8),
            Text(title ?? 'Map preview'),
            if (pins.isNotEmpty)
              Text(
                '${pins.length} provider${pins.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
