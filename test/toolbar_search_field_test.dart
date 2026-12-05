import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/widgets/toolbar_search_field.dart';

import 'helpers/l10n.dart';

/// ⌘F 复用搜索框时的两个契约：
/// - [ToolbarSearchFieldState.focusAndSelectAll] 能把焦点拉回并全选已有查询；
/// - 关闭折叠动画途中调用它，不会把搜索框撤掉。
void main() {
  Future<GlobalKey<ToolbarSearchFieldState>> pumpField(
    WidgetTester tester, {
    required List<int> closed,
  }) async {
    final key = GlobalKey<ToolbarSearchFieldState>();
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: Center(
            child: ToolbarSearchField(
              key: key,
              onChanged: (_) {},
              onClose: () => closed[0]++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return key;
  }

  testWidgets('focusAndSelectAll 把焦点拉回并全选已有查询', (tester) async {
    final closed = <int>[0];
    final key = await pumpField(tester, closed: closed);

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pumpAndSettle();

    // 先离开搜索框（模拟用户点到了别处）。
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    key.currentState!.focusAndSelectAll();
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    expect(
      editable.controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 3),
    );
    expect(closed[0], 0);
  });

  testWidgets('关闭折叠动画途中调用不会关闭搜索框', (tester) async {
    final closed = <int>[0];
    final key = await pumpField(tester, closed: closed);

    await tester.tap(find.byTooltip('关闭搜索'));
    // 折叠动画进行中（250ms 的 easeOutCubic）。
    await tester.pump(const Duration(milliseconds: 80));

    key.currentState!.focusAndSelectAll();
    await tester.pumpAndSettle();

    // 动画跑完也不该回调 onClose —— 搜索框还在。
    expect(closed[0], 0);
    expect(find.byType(TextField), findsOneWidget);
  });
}
