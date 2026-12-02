import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/format/currency.dart';
import '../../data/models/slot.dart';
import '../../data/repository.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../../state/services/service_detail_cubit.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';
import '../common/native_map_view.dart';
import '../common/state_widgets.dart';

class ServiceDetailPage extends StatelessWidget {
  const ServiceDetailPage({super.key, required this.serviceId});

  final String serviceId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Service details')),
      body: ServiceDetailView(serviceId: serviceId),
    );
  }
}

class ServiceDetailView extends StatelessWidget {
  const ServiceDetailView({
    super.key,
    required this.serviceId,
    this.embedded = false,
  });

  final String serviceId;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return BlocProvider<ServiceDetailCubit>(
      create: (context) => ServiceDetailCubit(
        repository: context.read<Repository>(),
        serviceId: serviceId,
      ),
      child: BlocListener<ConnectivityCubit, bool>(
        listenWhen: (previous, current) => !previous && current,
        listener: (context, _) => context.read<ServiceDetailCubit>().load(),
        child: BlocBuilder<ServiceDetailCubit, ServiceDetailState>(
          builder: (context, state) {
            if (state.status == ServiceDetailStatus.loading) {
              return const LoadingView(label: 'Loading service…');
            }
            if (state.status == ServiceDetailStatus.failure) {
              return ErrorView(
                message: state.message,
                onRetry: () => context.read<ServiceDetailCubit>().load(),
              );
            }
            final service = state.service!;
            final offline = context.watch<ConnectivityCubit>().state == false;
            final content = Column(
              children: [
                OfflineBanner(visible: offline),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CategoryIconBox(
                                      category: service.category,
                                      size: 52,
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            service.category.toUpperCase(),
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: scheme.primary,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            service.name,
                                            style: textTheme.headlineSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      AppCurrency.formatNpr(service.price),
                                      style: textTheme.headlineSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    MetaPill(
                                      icon: Icons.star_rounded,
                                      label:
                                          '${service.rating.toStringAsFixed(1)} rating',
                                      color: const Color(0xFFF59E0B),
                                    ),
                                    MetaPill(
                                      icon: Icons.schedule_rounded,
                                      label: '${service.durationMinutes} min',
                                    ),
                                    if (!service.active)
                                      MetaPill(
                                        icon: Icons.info_outline_rounded,
                                        label: 'Currently unavailable',
                                        color: scheme.error,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SectionCard(
                          title: 'About this service',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(service.description),
                              if (state.message.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  state.message,
                                  style: TextStyle(color: scheme.error),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SectionCard(
                          title: 'Provider & location',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.storefront_outlined,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      service.providerName,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Coordinates: '
                                '${service.providerLat.toStringAsFixed(4)}, '
                                '${service.providerLng.toStringAsFixed(4)}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                                child: NativeMapView(
                                  lat: service.providerLat,
                                  lng: service.providerLng,
                                  height: 180,
                                  title: service.providerName,
                                  pins: [
                                    NativeMapPin(
                                      id: service.id,
                                      name: service.providerName,
                                      subtitle: service.name,
                                      lat: service.providerLat,
                                      lng: service.providerLng,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SectionCard(
                          title: 'Pick a date & time slot',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (var index = 0; index < 3; index++) ...[
                                      if (index > 0)
                                        const SizedBox(width: AppSpacing.sm),
                                      Builder(
                                        builder: (context) {
                                          final date = DateTime.now()
                                              .add(Duration(days: index));
                                          final selected =
                                              state.selectedDate != null &&
                                                  _sameDay(
                                                    state.selectedDate!,
                                                    date,
                                                  );
                                          return ChoiceChip(
                                            label: Text(
                                              DateFormat('EEE d MMM')
                                                  .format(date),
                                            ),
                                            selected: selected,
                                            onSelected: offline
                                                ? null
                                                : (_) => context
                                                    .read<ServiceDetailCubit>()
                                                    .selectDate(date),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Available slots',
                                style: textTheme.labelLarge?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (state.availableSlots.isEmpty)
                                Text(
                                  offline
                                      ? 'Reconnect to check live availability.'
                                      : 'No slots on this date. Try another day.',
                                )
                              else
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.sm,
                                  children: state.availableSlots
                                      .map(
                                        (slot) => ActionChip(
                                          avatar: const Icon(
                                            Icons.schedule_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            DateFormat('HH:mm')
                                                .format(slot.startTime),
                                          ),
                                          onPressed: offline || !service.active
                                              ? null
                                              : () => Navigator.of(context)
                                                      .pushNamed(
                                                    '/bookings/create',
                                                    arguments: {
                                                      'serviceId': service.id,
                                                      'serviceName':
                                                          service.name,
                                                      'providerName':
                                                          service.providerName,
                                                      'category':
                                                          service.category,
                                                      'price': service.price,
                                                      'durationMinutes': service
                                                          .durationMinutes,
                                                      'slotId': slot.id,
                                                      'date': slot.startTime
                                                          .toIso8601String(),
                                                    },
                                                  ),
                                        ),
                                      )
                                      .toList(),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
            return embedded
                ? content
                : RefreshIndicator(
                    onRefresh: () => context.read<ServiceDetailCubit>().load(),
                    child: content,
                  );
          },
        ),
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

extension SlotTimeX on List<Slot> {
  List<Slot> get morning =>
      where((slot) => slot.startTime.hour < 12).toList(growable: false);
}
