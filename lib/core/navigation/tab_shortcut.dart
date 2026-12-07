import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// ⌘1…⌘5（macOS）/ Ctrl+1…5（其他平台）→ 0-based tab 序号。
///
/// 序号对应 [NavigationItem.values] 的顺序（见 `features/shell/shell_controller.dart`）
/// —— 新增 tab 时 Dart 这份自动跟随，原生「前往」菜单那份要手动同步。
///
/// 与 [isNowPlayingShortcut] 共用同一套「⌘ + 数字」判定。
int? tabIndexFromKeyEvent(KeyEvent event, {TargetPlatform? platform}) {
  final digit = _pressedDigit(event, platform);
  if (digit == null || digit < 1 || digit > _tabCount) return null;
  return digit - 1;
}

/// ⌘0（macOS）/ Ctrl+0（其他平台）：打开「正在播放」。
bool isNowPlayingShortcut(KeyEvent event, {TargetPlatform? platform}) =>
    _pressedDigit(event, platform) == 0;

/// 与 [NavigationItem.values] 的数量一致；原生「前往」菜单那份要手动同步。
const int _tabCount = 5;

/// 平台修饰键 + 主键盘数字行（`digit0…9`，不认小键盘），且不带 Shift / Alt。
///
/// 不认 Shift / Alt：⌘⇧3 是系统截图，⌘⌥1 之类留给以后的键位。
/// [platform] 只给测试注入，默认取 [defaultTargetPlatform]。
int? _pressedDigit(KeyEvent event, TargetPlatform? platform) {
  if (event is! KeyDownEvent) return null;
  final keys = HardwareKeyboard.instance;
  if (keys.isShiftPressed || keys.isAltPressed) return null;
  final primaryPressed = switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.macOS => keys.isMetaPressed,
    _ => keys.isControlPressed,
  };
  if (!primaryPressed) return null;
  final index = _digitKeys.indexOf(event.logicalKey);
  return index < 0 ? null : index;
}

/// 下标即数字本身（`digit0` → 0）。`LogicalKeyboardKey` 重载了 `==`，不能当
/// const Map 的 key，所以用 List + indexOf。
const List<LogicalKeyboardKey> _digitKeys = [
  LogicalKeyboardKey.digit0,
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];
