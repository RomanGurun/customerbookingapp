import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/format/currency.dart';
import '../../data/native/location_service.dart';
import '../../data/repository.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../../state/services/services_cubit.dart';
import '../../state/services/services_state.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';
import '../common/responsive_split_view.dart';
import '../common/semantics.dart';
import '../common/state_widgets.dart';
import 'service_detail_page.dart';

enum _PriceBucket {
  any('Any price', null, null),
  under1000('Under Rs. 1,000', null, 999.99),
  mid('Rs. 1,000–2,500', 1000, 2500),
  over2500('Over Rs. 2,500', 2500.01, null);

  const _PriceBucket(this.label, this.min, this.max);
  final String label;
  final double? min;
  final double? max;

  static _PriceBucket fromBounds(double? min, double? max) {
    for (final bucket in values) {
      if (bucket.min == min && bucket.max == max) return bucket;
    }
    return _PriceBucket.any;
  }
}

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
      child: BlocListener<ConnectivityCubit, bool>(
        listenWhen: (previous, current) => !previous && current,
        listener: (context, _) => context.read<ServicesCubit>().refresh(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isSplit = constraints.maxWidth >= 600;
            final offline = context.watch<ConnectivityCubit>().state == false;
            final servicesState = context.watch<ServicesCubit>().state;
            final priceBucket = _PriceBucket.fromBounds(
              servicesState.minPrice,
              servicesState.maxPrice,
            );
            return ResponsiveSplitView(
              list: Scaffold(
                appBar: AppBar(
                  title: const Text('Services'),
                  actions: [
                    SemanticIconButton(
                      icon: Icons.map_outlined,
                      label: 'Nearby providers',
                      onPressed: () =>
                          Navigator.of(context).pushNamed('/nearby'),
                    ),
                  ],
                ),
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OfflineBanner(visible: offline || servicesState.offline),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      child: TextField(
                        controller: _search,
                        decoration: const InputDecoration(
                          labelText: 'Search services',
                          hintText: 'e.g. cleaning, AC, tech…',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                        onChanged: (value) =>
                            context.read<ServicesCubit>().setQuery(value),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilterPillDropdown<String>(
                            icon: Icons.category_outlined,
                            value: servicesState.category,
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
                                context
                                    .read<ServicesCubit>()
                                    .setCategory(value);
                              }
                            },
                          ),
                          FilterPillDropdown<_PriceBucket>(
                            icon: Icons.payments_outlined,
                            value: priceBucket,
                            items: _PriceBucket.values
                                .map((bucket) => DropdownMenuItem(
                                      value: bucket,
                                      child: Text(bucket.label),
                                    ))
                                .toList(),
                            onChanged: (bucket) {
                              if (bucket != null) {
                                context
                                    .read<ServicesCubit>()
                                    .setPriceRange(bucket.min, bucket.max);
                              }
                            },
                          ),
                          FilterChip(
                            avatar:
                                const Icon(Icons.near_me_outlined, size: 16),
                            label: const Text('Nearest'),
                            selected: servicesState.sortByDistance,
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
                          if (!isSplit) {
                            Navigator.of(context).pushNamed('/services/$id');
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              detail: _selectedId == null
                  ? const EmptyDetailPlaceholder(
                      icon: Icons.home_repair_service_outlined,
                      title: 'Select a service',
                      subtitle:
                          'Choose a service to view provider details, map location, and available slots.',
                    )
                  : ServiceDetailView(
                      key: ValueKey<String>(_selectedId!),
                      serviceId: _selectedId!,
                      embedded: true,
                    ),
            );
          },
        ),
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return BlocBuilder<ServicesCubit, ServicesState>(
      builder: (context, state) {
        if (state.status == ServicesStatus.loading && state.items.isEmpty) {
          return const LoadingView(label: 'Loading services…');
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
            message: 'Try a different search, category, or price range.',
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
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              itemCount: state.items.length + (state.hasMore ? 1 : 0),
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                if (index == state.items.length) {
                  return const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final service = state.items[index];
                final isSelected = service.id == selectedId;
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    side: BorderSide(
                      color: isSelected
                          ? scheme.primary
                          : (Theme.of(context).dividerTheme.color ??
                              scheme.outlineVariant),
                      width: isSelected ? 1.8 : 1,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    onTap: () => onSelect(service.id),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CategoryIconBox(category: service.category),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        service.name,
                                        style: textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      AppCurrency.formatNpr(service.price),
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  service.providerName,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    MetaPill(
                                      icon: Icons.star_rounded,
                                      label: service.rating.toStringAsFixed(1),
                                      color: const Color(0xFFF59E0B),
                                    ),
                                    MetaPill(
                                      icon: Icons.schedule_rounded,
                                      label: '${service.durationMinutes} min',
                                    ),
                                    if (!service.active)
                                      MetaPill(
                                        icon: Icons.block_rounded,
                                        label: 'Unavailable',
                                        color: scheme.error,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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
