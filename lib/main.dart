import 'package:flutter/material.dart';

void main() => runApp(const ServeEasyApp());

/// Placeholder shell. Phase 2 replaces this with the full navigation tree.
class ServeEasyApp extends StatelessWidget {
  const ServeEasyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ServeEasy',
      home: Scaffold(
        appBar: AppBar(title: const Text('ServeEasy')),
        body: const Center(child: Text('Booking app skeleton')),
      ),
    );
  }
}
