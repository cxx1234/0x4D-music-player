import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/core/navigation/tab_shortcut.dart';
import 'package:txvziwm/features/shell/shell_controller.dart';

/// ⌘1…⌘5 切 tab 的键位判定。
///
/// 平台显式注入，不依赖宿主平台、也不动全局 `debugDefaultTargetPlatformOverride`
/// （用例结束时必须为 null，否则 binding 的不变量检查会失败）。
void main() {
  /// 累计「被判定为切 tab」的次数与序号（模拟 app.dart 的 late handler）。
  void attachHandler(List<int> hits, {required TargetPlatform platform}) {
    KeyEventResult handler(KeyEvent event) {
      final index = tabIndexFromKeyEvent(event, platform: platform);
      if (index == null) return KeyEventResult.ignored;
      hits.add(index);
      return KeyEventResult.handled;
    }

    FocusManager.instance.addLateKeyEventHandler(handler);
    addTearDown(() => FocusManager.instance.removeLateKeyEventHandler(handler));
  }

  /// 在 handler 里同时收集「⌘0 → 正在播放」的命中。
  void attachNowPlayingHandler(
    List<int> hits, {
    required TargetPlatform platform,
  }) {
    KeyEventResult handler(KeyEvent event) {
      if (!isNowPlayingShortcut(event, platform: platform)) {
        return KeyEventResult.ignored;
      }
      hits.add(0);
      return KeyEventResult.handled;
    }

    FocusManager.instance.addLateKeyEventHandler(handler);
    addTearDown(() => FocusManager.instance.removeLateKeyEventHandler(handler));
  }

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

  testWidgets('macOS：⌘1…⌘5 依次映射到 0…4（抬起不重复计数）', (tester) async {
    final hits = <int>[];
    attachHandler(hits, platform: TargetPlatform.macOS);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
    ];
    for (final digit in digits) {
      await pressCombo(
        tester,
        digit,
        modifiers: [LogicalKeyboardKey.metaLeft],
        platform: 'macos',
      );
    }

    expect(hits, [0, 1, 2, 3, 4]);
  });

  testWidgets('macOS：⇧⌘1 / ⌥⌘1 / 裸 1 都不命中', (tester) async {
    final hits = <int>[];
    attachHandler(hits, platform: TargetPlatform.macOS);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    await pressCombo(
      tester,
      LogicalKeyboardKey.digit1,
      modifiers: [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.shiftLeft],
      platform: 'macos',
    );
    await pressCombo(
      tester,
      LogicalKeyboardKey.digit1,
      modifiers: [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.altLeft],
      platform: 'macos',
    );
    await pressCombo(tester, LogicalKeyboardKey.digit1, platform: 'macos');

    expect(hits, isEmpty);
  });

  testWidgets('非 macOS：Ctrl+1 命中，⌘1 不命中', (tester) async {
    final hits = <int>[];
    attachHandler(hits, platform: TargetPlatform.windows);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    await pressCombo(
      tester,
      LogicalKeyboardKey.digit1,
      modifiers: [LogicalKeyboardKey.controlLeft],
    );
    await pressCombo(
      tester,
      LogicalKeyboardKey.digit1,
      modifiers: [LogicalKeyboardKey.metaLeft],
    );

    expect(hits, [0]);
  });

  testWidgets('⌘0 命中「正在播放」，⇧⌘0 不命中', (tester) async {
    final hits = <int>[];
    attachNowPlayingHandler(hits, platform: TargetPlatform.macOS);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    await pressCombo(
      tester,
      LogicalKeyboardKey.digit0,
      modifiers: [LogicalKeyboardKey.metaLeft],
      platform: 'macos',
    );
    expect(hits, [0]);

    await pressCombo(
      tester,
      LogicalKeyboardKey.digit0,
      modifiers: [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.shiftLeft],
      platform: 'macos',
    );
    expect(hits, [0]);
  });

  testWidgets('⌘0 不会被切 tab 的判定吞走，⌘1…⌘5 也不会被它误判', (tester) async {
    final tabs = <int>[];
    attachHandler(tabs, platform: TargetPlatform.macOS);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    for (final key in [LogicalKeyboardKey.digit0, LogicalKeyboardKey.digit1]) {
      await pressCombo(
        tester,
        key,
        modifiers: [LogicalKeyboardKey.metaLeft],
        platform: 'macos',
      );
    }

    // ⌘0 不产生 tab 序号；⌘1 产生 0。
    expect(tabs, [0]);
  });

  testWidgets('⌘6…⌘9 / 小键盘数字不算（避免误吞）', (tester) async {
    final hits = <int>[];
    attachHandler(hits, platform: TargetPlatform.macOS);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));

    for (final digit in [
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit9,
      LogicalKeyboardKey.numpad1,
    ]) {
      await pressCombo(
        tester,
        digit,
        modifiers: [LogicalKeyboardKey.metaLeft],
        platform: 'macos',
      );
    }

    expect(hits, isEmpty);
  });

  test('序号与 NavigationItem.values 的顺序一致（新增 tab 时同步原生菜单）', () {
    expect(NavigationItem.values.map((item) => item.name), [
      'library',
      'albums',
      'artists',
      'playlists',
      'settings',
    ]);
  });
}
