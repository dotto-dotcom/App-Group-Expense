import 'package:flutter_test/flutter_test.dart';
import 'package:app_group_expense/main.dart';

void main() {
  testWidgets('App renders demo screen smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that the title of demo screen is displayed.
    expect(find.text('Widgets Demo - Huy'), findsOneWidget);
  });
}
