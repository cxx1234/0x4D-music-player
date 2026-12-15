import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/app/router.dart';

void main() {
  testWidgets('播放页展开首帧不会把进度写成 1.0（_RevealGate 阈值不被绕过）', (tester) async {
    final progress = ValueNotifier<double>(0);
    addTearDown(progress.dispose);
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        home: const Scaffold(body: Text('home')),
      ),
    );

    navKey.currentState!.push(
      AppRouter.bottomUpRoute(
        const Scaffold(body: Text('player')),
        progress: progress,
      ),
    );
    // 首帧 offstage 构建：ModalRoute.animation 指向 kAlwaysCompleteAnimation(1.0)，
    // 不能把它当成真实进度写出去。
    await tester.pump();
    expect(progress.value, 0);

    // 第一帧 tick 只确定起始时间（值仍为 0），再推一段才进入动画中段。
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 150));
    expect(progress.value, greaterThan(0));
    expect(progress.value, lessThan(1));

    // 动画走完才到 1。
    await tester.pump(const Duration(milliseconds: 400));
    expect(progress.value, 1);
  });
}
