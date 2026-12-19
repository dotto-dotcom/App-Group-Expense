import 'package:app_group_expense/core/theme.dart';
import 'package:app_group_expense/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Module C preview renders balance tab smoke test', (
    WidgetTester tester,
  ) async {
    final themeController = ThemeController();

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeController>.value(
        value: themeController,
        child: const GroupExpenseApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Số dư thành viên'), findsOneWidget);
    expect(find.text('Bạn được nhận'), findsOneWidget);
    expect(find.text('Bạn đang nợ'), findsOneWidget);
  });
}
