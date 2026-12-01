import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../state/session/session_cubit.dart';
import '../../state/session/session_state.dart';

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
          child: Semantics(
            label: 'Checking your session',
            child: const CircularProgressIndicator(),
          ),
        ),
      ),
    );
  }
}
