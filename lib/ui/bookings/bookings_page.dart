import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../data/models/booking.dart';
import '../../data/repository.dart';
import '../../state/bookings/bookings_cubit.dart';
import '../../state/bookings/bookings_state.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';
import '../common/responsive_split_view.dart';
import '../common/semantics.dart';
import '../common/state_widgets.dart';
import 'booking_detail_page.dart';

const _tabs = [
  'ALL',
  'UPCOMING',
  'PENDING',
  'CONFIRMED',
  'IN_PROGRESS',
  'COMPLETED',
  'CANCELLED'
];

class BookingsPage extends StatefulWidget {
  const BookingsPage({super.key, this.cubit});

  /// Injected in widget tests; the app creates its own cubit.
  final BookingsCubit? cubit;

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final child = BlocListener<ConnectivityCubit, bool>(
      listenWhen: (previous, current) => !previous && current,
      listener: (context, _) => context.read<BookingsCubit>().refresh(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isSplit = constraints.maxWidth >= 600;
          final offline = context.watch<ConnectivityCubit>().state == false;
          final bookingsState = context.watch<BookingsCubit>().state;
          return ResponsiveSplitView(
            list: Scaffold(
              appBar: AppBar(
                title: const Text('My bookings'),
                actions: [
                  SemanticIconButton(
                    icon: Icons.refresh_rounded,
                    label: 'Refresh bookings',
                    onPressed: () => context.read<BookingsCubit>().refresh(),
                  ),
                ],
              ),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OfflineBanner(visible: offline || bookingsState.offline),
                  const SizedBox(height: AppSpacing.xs),
                  _FilterTabs(selected: bookingsState.filter),
                  _LastSynced(time: bookingsState.lastSynced),
                  Expanded(
                    child: _BookingList(
                      selectedId: _selectedId,
                      onSelect: (id) {
                        setState(() => _selectedId = id);
                        if (!isSplit) {
                          Navigator.of(context).pushNamed('/bookings/$id');
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            detail: _selectedId == null
                ? const EmptyDetailPlaceholder(
                    icon: Icons.event_note_outlined,
                    title: 'Select a booking',
                    subtitle:
                        'Choose a booking to inspect its status timeline, notes, and live updates.',
                  )
                : BookingDetailView(
                    key: ValueKey<String>(_selectedId!),
                    bookingId: _selectedId!,
                    embedded: true,
                  ),
          );
        },
      ),
    );

    return widget.cubit != null
        ? BlocProvider<BookingsCubit>.value(value: widget.cubit!, child: child)
        : BlocProvider<BookingsCubit>(
            create: (context) =>
                BookingsCubit(repository: context.read<Repository>()),
            child: child,
          );
  }
}

class _FilterTabs extends StatelessWidget {
  const _FilterTabs({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          for (var index = 0; index < _tabs.length; index++) ...[
            if (index > 0) const SizedBox(width: AppSpacing.sm),
            Builder(
              builder: (context) {
                final value = _tabs[index];
                final label = value == 'ALL'
                    ? 'All'
                    : value.replaceAll('_', ' ').toLowerCase();
                return FilterChip(
                  label: Text(label[0].toUpperCase() + label.substring(1)),
                  selected: selected == value,
                  onSelected: (_) =>
                      context.read<BookingsCubit>().setFilter(value),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _LastSynced extends StatelessWidget {
  const _LastSynced({this.time});

  final DateTime? time;

  @override
  Widget build(BuildContext context) {
    if (time == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Icon(
            Icons.sync_rounded,
            size: 14,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            'Last synced ${DateFormat('HH:mm:ss').format(time!)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  const _BookingList({required this.selectedId, required this.onSelect});

  final String? selectedId;
  final void Function(String id) onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return BlocBuilder<BookingsCubit, BookingsState>(
      builder: (context, state) {
        if (state.status == BookingsStatus.loading && state.items.isEmpty) {
          return const LoadingView(label: 'Loading bookings…');
        }
        if (state.status == BookingsStatus.failure && state.items.isEmpty) {
          return ErrorView(
            message: state.message,
            onRetry: () => context.read<BookingsCubit>().refresh(),
          );
        }
        if (state.isEmpty) {
          return EmptyView(
            title: 'No bookings here yet',
            message: 'Try another status filter.',
            onRetry: () => context.read<BookingsCubit>().refresh(),
          );
        }
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 120) {
              context.read<BookingsCubit>().loadMore();
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: () => context.read<BookingsCubit>().refresh(),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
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
                final booking = state.items[index];
                final isSelected = booking.id == selectedId;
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
                  child: ListTile(
                    selected: isSelected,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            booking.serviceName,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        StatusBadge(status: booking.status),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        '#${booking.id} · '
                        '${DateFormat('d MMM · HH:mm').format(booking.slot.startTime)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => onSelect(booking.id),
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

extension BookingDateX on Booking {
  String get shortDate => DateFormat('d MMM').format(date);
}
