import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../data/native/notification_service.dart';
import '../../data/repository.dart';
import '../../state/bookings/bookings_cubit.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/state_widgets.dart';

class BookingCreatePage extends StatefulWidget {
  const BookingCreatePage({super.key, required this.args});

  final Map<String, dynamic> args;

  @override
  State<BookingCreatePage> createState() => _BookingCreatePageState();
}

class _BookingCreatePageState extends State<BookingCreatePage> {
  final _notes = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final cubit = context.read<BookingsCubit>();
    final notifications = context.read<NotificationService>();
    final booking = await cubit.createBooking(
      serviceId: widget.args['serviceId'] as String,
      slotId: widget.args['slotId'] as String,
      date: DateTime.parse(widget.args['date'] as String),
      notes: _notes.text.trim(),
    );
    if (!mounted) return;
    if (booking == null) {
      setState(() {
        _submitting = false;
        _error = cubit.state.message.isNotEmpty
            ? cubit.state.message
            : 'Could not create booking';
      });
      return;
    }

    // First successful booking is a sensible moment to ask for notifications.
    await _askForNotifications(notifications);
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }

  Future<void> _askForNotifications(NotificationService notifications) async {
    final permission = await notifications.requestPermission();
    if (!mounted || permission != NotificationPermission.denied) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Booking confirmed. Notifications are off — enable them in Settings '
          'to get live status updates.',
        ),
        action: SnackBarAction(
          label: 'Settings',
          onPressed: notifications.openSettings,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(widget.args['date'] as String);
    final offline = context.watch<ConnectivityCubit>().state == false;
    return BlocProvider<BookingsCubit>(
      create: (context) =>
          BookingsCubit(repository: context.read<Repository>()),
      child: Scaffold(
        appBar: AppBar(title: const Text('Confirm booking')),
        body: SafeArea(
          child: Column(
            children: [
              OfflineBanner(visible: offline),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Service',
                                    style:
                                        Theme.of(context).textTheme.labelLarge,
                                  ),
                                  Text(widget.args['serviceName'] as String? ??
                                      'Selected service'),
                                  const SizedBox(height: 12),
                                  Text(
                                    'When',
                                    style:
                                        Theme.of(context).textTheme.labelLarge,
                                  ),
                                  Text(
                                    DateFormat('EEEE d MMMM · HH:mm')
                                        .format(date),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          TextField(
                            controller: _notes,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Notes for the provider',
                              alignLabelWithHint: true,
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error),
                            ),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: _submitting || offline ? null : _confirm,
                            child: _submitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Text('Confirm booking'),
                          ),
                          if (offline) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Reconnect to confirm this booking.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
