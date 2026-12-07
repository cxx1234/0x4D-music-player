import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/widgets/loading_state.dart';

/// 加载态的两个契约：延迟出现（避免快加载闪一下）、可带文案。
void main() {
  double opacityOf(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find.descendant(
          of: find.byType(LoadingState),
          matching: find.byType(FadeTransition),
        ),
      )
      .opacity
      .value;

  testWidgets('120ms 内不显示，之后淡入', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LoadingState())),
    );

    // 计时器未到点：整块透明（widget 在树上，但不可见）。
    expect(opacityOf(tester), 0);

    // 越过延迟后开始淡入。
    await tester.pump(LoadingState.delay);
    await tester.pump(const Duration(milliseconds: 80));
    expect(opacityOf(tester), greaterThan(0));

    await tester.pump(const Duration(milliseconds: 200));
    expect(opacityOf(tester), 1);
  });

  testWidgets('可选文案会渲染在环下方', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LoadingState(label: '正在载入曲库')),
      ),
    );
    await tester.pump(LoadingState.delay);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('正在载入曲库'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('fill: false 时不撑满空间', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Align(child: LoadingState(fill: false))),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(LoadingState),
        matching: find.byType(Center),
      ),
      findsNothing,
    );
  });
}
