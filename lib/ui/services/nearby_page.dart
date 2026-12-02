import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/service_model.dart';
import '../../data/native/location_service.dart';
import '../../data/repository.dart';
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
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby providers')),
      body: FutureBuilder<_NearbyData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Finding providers…');
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return ErrorView(
              message: '${snapshot.error ?? 'Could not load nearby providers'}',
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
              NativeMapView(
                lat: focus.lat,
                lng: focus.lng,
                pins: pins,
                height: MediaQuery.sizeOf(context).width >= 700 ? 320 : 220,
                title:
                    _liveCoords == null ? 'Nearby providers' : 'Your location',
                onPinTap: _openService,
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: data.services.length,
                  itemBuilder: (context, index) {
                    final service = data.services[index];
                    return ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(service.providerName),
                      subtitle: Text(service.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openService(service.id),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NearbyData {
  const _NearbyData({required this.coords, required this.services});

  final Coordinates? coords;
  final List<ServiceModel> services;
}
