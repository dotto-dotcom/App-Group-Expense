import 'package:app_group_expense/core/theme.dart';
import 'package:app_group_expense/core/widgets/widgets_demo_screen.dart';
import 'package:app_group_expense/dev/module_c_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Module C preview renders balance tab smoke test', (
    WidgetTester tester,
  ) async {
    final themeController = ThemeController();

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeController>.value(
        value: themeController,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ModuleCPreviewHome(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Số dư thành viên'), findsOneWidget);
    expect(find.text('Bạn được nhận'), findsOneWidget);
    expect(find.text('Bạn đang nợ'), findsOneWidget);
  });

  testWidgets('Widgets demo screen renders smoke test', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: WidgetsDemoScreen()));

    expect(find.text('Thử nghiệm Giao diện - Huy'), findsOneWidget);
  });
}
