import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/core/navigation/search_shortcut.dart';

/// ⌘F 搜索快捷键的判定与「只在 Shell 在栈顶时生效」的守卫。
///
/// 接线方式与 `app.dart` 一致：判定函数注册为 **late** key handler，只有
/// 对话框 / 弹层菜单 / 文本输入都没处理该键时才轮到它。
void main() {
  /// 模拟 app.dart：命中就计数并消费，否则放行。
  ///
  /// 平台显式注入 —— 不依赖宿主平台，也不改全局 `debugDefaultTargetPlatformOverride`
  /// （那个变量在用例结束时必须为 null，否则 binding 的不变量检查会失败）。
  void attachHandler(
    List<int> handled, {
    TargetPlatform platform = TargetPlatform.macOS,
  }) {
    KeyEventResult handler(KeyEvent event) {
      if (!isSearchShortcut(event, platform: platform)) {
        return KeyEventResult.ignored;
      }
      handled[0]++;
      return KeyEventResult.handled;
    }

    FocusManager.instance.addLateKeyEventHandler(handler);
    addTearDown(() => FocusManager.instance.removeLateKeyEventHandler(handler));
  }

  /// 按下并松开一个组合键（先按修饰键，后按主键；松开顺序相反）。
  Future<void> pressCombo(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    List<LogicalKeyboardKey> modifiers = const [],
    String? platform,
  }) async {
    for (final modifier in modifiers) {
      await tester.sendKeyDownEvent(modifier, platform: platform);
    }
    await tester.sendKeyDownEvent(key, platform: platform);
    await tester.sendKeyUpEvent(key, platform: platform);
    for (final modifier in modifiers.reversed) {
      await tester.sendKeyUpEvent(modifier, platform: platform);
    }
    await tester.pump();
  }

  testWidgets('macOS：⌘F 命中一次（抬起不重复计数）', (tester) async {
    final handled = <int>[0];
    attachHandler(handled);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    await pressCombo(
      tester,
      LogicalKeyboardKey.keyF,
      modifiers: [LogicalKeyboardKey.metaLeft],
      platform: 'macos',
    );

    expect(handled[0], 1);
  });

  testWidgets('macOS：⇧⌘F / ⌥⌘F / 裸 F 都不命中', (tester) async {
    final handled = <int>[0];
    attachHandler(handled);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    await pressCombo(
      tester,
      LogicalKeyboardKey.keyF,
      modifiers: [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.shiftLeft],
      platform: 'macos',
    );
    await pressCombo(
      tester,
      LogicalKeyboardKey.keyF,
      modifiers: [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.altLeft],
      platform: 'macos',
    );
    await pressCombo(tester, LogicalKeyboardKey.keyF, platform: 'macos');

    expect(handled[0], 0);
  });

  testWidgets('非 macOS：Ctrl+F 命中，⌘F 不命中', (tester) async {
    final handled = <int>[0];
    attachHandler(handled, platform: TargetPlatform.windows);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    await pressCombo(
      tester,
      LogicalKeyboardKey.keyF,
      modifiers: [LogicalKeyboardKey.controlLeft],
    );
    expect(handled[0], 1);

    await pressCombo(
      tester,
      LogicalKeyboardKey.keyF,
      modifiers: [LogicalKeyboardKey.metaLeft],
    );
    expect(handled[0], 1);
  });

  testWidgets('只有 Shell 在栈顶时才交给它；压了详情页就不生效', (tester) async {
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        home: const Scaffold(body: Text('shell')),
      ),
    );

    expect(shouldHandleSearchShortcut(navKey.currentState), isTrue);

    navKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('detail')),
      ),
    );
    await tester.pumpAndSettle();
    expect(shouldHandleSearchShortcut(navKey.currentState), isFalse);

    navKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(shouldHandleSearchShortcut(navKey.currentState), isTrue);

    expect(shouldHandleSearchShortcut(null), isFalse);
  });
}
