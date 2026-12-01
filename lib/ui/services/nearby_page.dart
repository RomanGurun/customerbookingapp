import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/service_model.dart';
import '../../data/repository.dart';
import '../common/state_widgets.dart';

/// Placeholder for the native MapKit platform view added in Phase 3.
/// The list proves the distance sorting and location contract.
class NearbyPage extends StatelessWidget {
  const NearbyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<Repository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby providers')),
      body: FutureBuilder(
        future: repository.getServices(
          lat: 51.5072,
          lng: -0.1276,
          sortByDistance: true,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Finding providers…');
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: '${snapshot.error}',
              onRetry: () => (context as Element).markNeedsBuild(),
            );
          }
          final services = (snapshot.data?.items ?? <ServiceModel>[])
              .where((service) => service.active)
              .toList();
          if (services.isEmpty) {
            return const EmptyView(title: 'No providers nearby');
          }

          return Column(
            children: [
              Container(
                height: 180,
                width: double.infinity,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.map_outlined, size: 64),
                    Positioned(
                      bottom: 12,
                      child: Text(
                        'Native MapKit view loads here',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: services.length,
                  itemBuilder: (context, index) {
                    final service = services[index];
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
