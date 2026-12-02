import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/service_model.dart';
import '../../data/native/location_service.dart';
import '../../data/repository.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';
import '../common/native_map_view.dart';
import '../common/state_widgets.dart';

class NearbyPage extends StatefulWidget {
  const NearbyPage({super.key});

  @override
  State<NearbyPage> createState() => _NearbyPageState();
}

class _NearbyPageState extends State<NearbyPage> {
  Future<_NearbyData>? _data;
  LocationService? _location;
  StreamSubscription<Coordinates>? _locationSub;
  Coordinates? _liveCoords;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data != null) return;

    _location = context.read<LocationService>();
    _locationSub = _location!.watch().listen(_onLocation);
    _data = _load(_location!);
  }

  @override
  void dispose() {
    _locationSub?.cancel();
    final location = _location;
    if (location != null) {
      unawaited(location.stop());
    }
    super.dispose();
  }

  void _onLocation(Coordinates coords) {
    if (!mounted || _liveCoords != null) return;
    setState(() => _liveCoords = coords);
  }

  Future<_NearbyData> _load(LocationService location) async {
    final repository = context.read<Repository>();
    final coords = await location.current();
    final result = await repository.getServices(
      lat: coords?.lat,
      lng: coords?.lng,
      sortByDistance: coords != null,
    );
    final services = result.items.where((service) => service.active).toList();
    return _NearbyData(coords: coords, services: services);
  }

  void _retry() => setState(() => _data = _load(_location!));

  void _openService(String id) {
    Navigator.of(context).pushNamed('/services/$id');
  }

  @override
  Widget build(BuildContext context) {
    final offline = context.watch<ConnectivityCubit>().state == false;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return BlocListener<ConnectivityCubit, bool>(
      listenWhen: (previous, current) => !previous && current,
      listener: (context, _) => _retry(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Nearby providers')),
        body: Column(
          children: [
            OfflineBanner(visible: offline),
            Expanded(
              child: FutureBuilder<_NearbyData>(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingView(label: 'Finding providers…');
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return ErrorView(
                      message:
                          '${snapshot.error ?? 'Could not load nearby providers'}',
                      onRetry: _retry,
                    );
                  }
                  final data = snapshot.data!;
                  if (data.services.isEmpty) {
                    return const EmptyView(title: 'No providers nearby');
                  }

                  final focus = _liveCoords ??
                      data.coords ??
                      (
                        lat: data.services.first.providerLat,
                        lng: data.services.first.providerLng,
                      );
                  final pins = data.services
                      .map(
                        (service) => NativeMapPin(
                          id: service.id,
                          name: service.providerName,
                          subtitle: service.name,
                          lat: service.providerLat,
                          lng: service.providerLng,
                        ),
                      )
                      .toList();

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.md,
                        ),
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _liveCoords != null
                                          ? Icons.my_location_rounded
                                          : Icons.location_on_outlined,
                                      size: 16,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        _liveCoords != null
                                            ? 'Live GPS active · Tap a pin to open'
                                            : 'Showing nearby providers · Tap a pin',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              NativeMapView(
                                lat: focus.lat,
                                lng: focus.lng,
                                userLat: _liveCoords?.lat ?? data.coords?.lat,
                                userLng: _liveCoords?.lng ?? data.coords?.lng,
                                pins: pins,
                                height: MediaQuery.sizeOf(context).width >= 700
                                    ? 300
                                    : 220,
                                title: _liveCoords == null
                                    ? 'Nearby providers'
                                    : 'Your location',
                                onPinTap: _openService,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.xl,
                          ),
                          itemCount: data.services.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.md),
                          itemBuilder: (context, index) {
                            final service = data.services[index];
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: AppSpacing.xs,
                                ),
                                leading:
                                    CategoryIconBox(category: service.category),
                                title: Text(
                                  service.providerName,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${service.name} · '
                                  '£${service.price.toStringAsFixed(0)} · '
                                  '★ ${service.rating.toStringAsFixed(1)}',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _openService(service.id),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NearbyData {
  const _NearbyData({required this.coords, required this.services});

  final Coordinates? coords;
  final List<ServiceModel> services;
}
