import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/native/notification_service.dart';
import '../../data/repository.dart';
import '../../state/session/session_cubit.dart';
import '../../state/session/session_state.dart';
import '../common/app_brand.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isMock = context.read<Repository>().supportsMockStatus;
    final notifications = context.read<NotificationService>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: BlocBuilder<SessionCubit, SessionState>(
        builder: (context, state) {
          final user = state.user;
          final initial = (user?.name.trim().isNotEmpty == true
                  ? user!.name.trim()
                  : 'Customer')
              .substring(0, 1)
              .toUpperCase();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          children: [
                            Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    scheme.primary,
                                    Color.lerp(scheme.primary, scheme.tertiary,
                                            0.45) ??
                                        scheme.primary,
                                  ],
                                ),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                initial,
                                style: textTheme.headlineMedium?.copyWith(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              user?.name ?? 'Customer',
                              style: textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              user?.email.isNotEmpty == true
                                  ? user!.email
                                  : 'Signed in with a restored session',
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            MetaPill(
                              icon: Icons.verified_user_outlined,
                              label: user?.role ?? 'CUSTOMER',
                              color: scheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SectionCard(
                      title: 'Application',
                      child: Column(
                        children: [
                          _AccountRow(
                            icon: Icons.apps_rounded,
                            label: 'App',
                            value: '${AppBrand.name} · ${AppBrand.tagline}',
                          ),
                          const Divider(height: AppSpacing.xl),
                          _AccountRow(
                            icon: Icons.cloud_outlined,
                            label: 'Data source',
                            value:
                                isMock ? 'In-app Mock API' : 'Live Backend API',
                          ),
                          const Divider(height: AppSpacing.xl),
                          Row(
                            children: [
                              Icon(
                                Icons.notifications_outlined,
                                size: 20,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  'Notification settings',
                                  style: textTheme.bodyMedium,
                                ),
                              ),
                              TextButton(
                                onPressed: notifications.openSettings,
                                child: const Text('Open Settings'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton.tonalIcon(
                      onPressed: () => context.read<SessionCubit>().logout(),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              Text(value, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
