import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/ui/common/responsive_split_view.dart';

void main() {
  testWidgets('shows both panes at iPad portrait content width',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 688,
              height: 600,
              child: ResponsiveSplitView(
                list: Text('service list'),
                detail: Text('service detail'),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('service list'), findsOneWidget);
    expect(find.text('service detail'), findsOneWidget);
  });

  testWidgets('shows only the list on a phone width', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 390,
              height: 600,
              child: ResponsiveSplitView(
                list: Text('service list'),
                detail: Text('service detail'),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('service list'), findsOneWidget);
    expect(find.text('service detail'), findsNothing);
  });
}
