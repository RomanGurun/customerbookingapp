import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../data/models/booking.dart';
import '../../data/models/booking_status.dart';
import '../../data/repository.dart';
import '../../state/bookings/bookings_cubit.dart';
import '../../state/bookings/bookings_state.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/responsive_split_view.dart';
import '../common/state_widgets.dart';
import 'booking_detail_page.dart';

const _tabs = [
  'ALL',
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
    final child = Builder(
      builder: (context) {
        final offline = context.watch<ConnectivityCubit>().state == false;
        return ResponsiveSplitView(
          list: Scaffold(
            appBar: AppBar(
              title: const Text('My bookings'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh bookings',
                  onPressed: () => context.read<BookingsCubit>().refresh(),
                ),
              ],
            ),
            body: Column(
              children: [
                OfflineBanner(
                    visible: offline ||
                        context.watch<BookingsCubit>().state.offline),
                _FilterTabs(
                    selected: context.watch<BookingsCubit>().state.filter),
                _LastSynced(
                    time: context.watch<BookingsCubit>().state.lastSynced),
                Expanded(
                    child: _BookingList(
                        selectedId: _selectedId,
                        onSelect: (id) {
                          setState(() => _selectedId = id);
                        })),
              ],
            ),
          ),
          detail: _selectedId == null
              ? const Center(child: Text('Select a booking to see details'))
              : BookingDetailView(bookingId: _selectedId!, embedded: true),
        );
      },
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
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var index = 0; index < _tabs.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text(
        'Last synced ${DateFormat('HH:mm:ss').format(time!)}',
        style: Theme.of(context).textTheme.bodySmall,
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
    return BlocBuilder<BookingsCubit, BookingsState>(
      builder: (context, state) {
        if (state.status == BookingsStatus.loading && state.items.isEmpty) {
          return const LoadingView();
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
        return RefreshIndicator(
          onRefresh: () => context.read<BookingsCubit>().refresh(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: state.items.length,
            itemBuilder: (context, index) {
              final booking = state.items[index];
              return Card(
                child: ListTile(
                  selected: booking.id == selectedId,
                  title: Text(booking.serviceName),
                  subtitle: Text(
                    '${booking.status.label} · '
                    '${DateFormat('d MMM · HH:mm').format(booking.slot.startTime)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    onSelect(booking.id);
                    if (MediaQuery.sizeOf(context).width < 720) {
                      Navigator.of(context)
                          .pushNamed('/bookings/${booking.id}');
                    }
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}

extension BookingDateX on Booking {
  String get shortDate => DateFormat('d MMM').format(date);
}
