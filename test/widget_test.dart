import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/main.dart';

void main() {
  testWidgets('app shell renders the ServeEasy title', (tester) async {
    await tester.pumpWidget(const ServeEasyApp());

    expect(find.text('ServeEasy'), findsWidgets);
    expect(find.text('Booking app skeleton'), findsOneWidget);
  });
}
