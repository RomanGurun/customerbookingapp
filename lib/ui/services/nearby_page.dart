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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load();
  }

  Future<_NearbyData> _load() async {
    final location = context.read<LocationService>();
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

  void _retry() => setState(() => _data = _load());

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

          final focus = data.coords ??
              (
                lat: data.services.first.providerLat,
                lng: data.services.first.providerLng,
              );
          return Column(
            children: [
              NativeMapView(
                lat: focus.lat,
                lng: focus.lng,
                title: data.coords == null
                    ? data.services.first.providerName
                    : 'Your location',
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
                      onTap: () => Navigator.of(context).pushNamed(
                        '/services/${service.id}',
                      ),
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
