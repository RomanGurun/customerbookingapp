import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/native/location_service.dart';
import '../../data/repository.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../../state/services/services_cubit.dart';
import '../../state/services/services_state.dart';
import '../common/responsive_split_view.dart';
import '../common/state_widgets.dart';
import 'service_detail_page.dart';

class ServiceListPage extends StatefulWidget {
  const ServiceListPage({super.key});

  @override
  State<ServiceListPage> createState() => _ServiceListPageState();
}

class _ServiceListPageState extends State<ServiceListPage> {
  String? _selectedId;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ServicesCubit>(
      create: (context) => ServicesCubit(
        repository: context.read<Repository>(),
        location: () => context.read<LocationService>().current(),
      ),
      child: Builder(
        builder: (context) {
          final offline = context.watch<ConnectivityCubit>().state == false;
          return ResponsiveSplitView(
            list: Scaffold(
              appBar: AppBar(
                title: const Text('Services'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.map_outlined),
                    tooltip: 'Nearby providers',
                    onPressed: () => Navigator.of(context).pushNamed('/nearby'),
                  ),
                ],
              ),
              body: Column(
                children: [
                  OfflineBanner(
                      visible: offline ||
                          context.watch<ServicesCubit>().state.offline),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                        labelText: 'Search services',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (value) =>
                          context.read<ServicesCubit>().setQuery(value),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DropdownButton<String>(
                          value: context.watch<ServicesCubit>().state.category,
                          items: const [
                            'All',
                            'Cleaning',
                            'Repair',
                            'Beauty',
                            'Tech',
                            'Delivery',
                            'Tutoring',
                          ]
                              .map((value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(value),
                                  ))
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              context.read<ServicesCubit>().setCategory(value);
                            }
                          },
                        ),
                        FilterChip(
                          label: const Text('Nearest'),
                          selected: context
                              .watch<ServicesCubit>()
                              .state
                              .sortByDistance,
                          onSelected: (value) => context
                              .read<ServicesCubit>()
                              .setSortByDistance(value),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                      child: _ServiceList(
                          selectedId: _selectedId,
                          onSelect: (id) {
                            setState(() => _selectedId = id);
                            // Phones show the list on its own, so push the
                            // detail page instead of silently selecting it.
                            if (MediaQuery.sizeOf(context).width < 600) {
                              Navigator.of(context).pushNamed('/services/$id');
                            }
                          })),
                ],
              ),
            ),
            detail: _selectedId == null
                ? const Center(child: Text('Select a service to see details'))
                : ServiceDetailView(serviceId: _selectedId!, embedded: true),
          );
        },
      ),
    );
  }
}

class _ServiceList extends StatelessWidget {
  const _ServiceList({required this.selectedId, required this.onSelect});

  final String? selectedId;
  final void Function(String id) onSelect;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ServicesCubit, ServicesState>(
      builder: (context, state) {
        if (state.status == ServicesStatus.loading && state.items.isEmpty) {
          return const LoadingView();
        }
        if (state.status == ServicesStatus.failure && state.items.isEmpty) {
          return ErrorView(
            message: state.message,
            onRetry: () => context.read<ServicesCubit>().refresh(),
          );
        }
        if (state.isEmpty) {
          return EmptyView(
            title: 'No services found',
            message: 'Try a different search or category.',
            onRetry: () => context.read<ServicesCubit>().refresh(),
          );
        }

        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 120) {
              context.read<ServicesCubit>().loadMore();
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: () => context.read<ServicesCubit>().refresh(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.items.length + (state.hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == state.items.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final service = state.items[index];
                return Card(
                  child: ListTile(
                    selected: service.id == selectedId,
                    title: Text(service.name),
                    subtitle: Text(
                      '${service.category} · ${service.durationMinutes} min'
                      ' · £${service.price.toStringAsFixed(0)}',
                    ),
                    trailing: service.active
                        ? const Icon(Icons.chevron_right)
                        : const Chip(label: Text('Unavailable')),
                    onTap: () => onSelect(service.id),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
