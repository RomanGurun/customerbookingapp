import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../state/session/session_cubit.dart';
import '../../state/session/session_state.dart';
import '../common/app_brand.dart';
import '../common/app_theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocListener<SessionCubit, SessionState>(
        listener: (context, state) {
          if (state.status == SessionStatus.unauthenticated) {
            Navigator.of(context)
                .pushNamedAndRemoveUntil('/login', (_) => false);
          } else if (state.status == SessionStatus.authenticated) {
            Navigator.of(context)
                .pushNamedAndRemoveUntil('/home', (_) => false);
          }
        },
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(),
                const SizedBox(height: AppSpacing.xl),
                Semantics(
                  label: 'Checking your session',
                  child: const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
