import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// ⌘F（macOS）/ Ctrl+F（其他平台）：聚焦**当前页面**的搜索框。
///
/// 只认不带 Shift / Alt 的组合，给将来的 ⌘⇧F 之类留出键位。
///
/// 与 Esc / 返回一样由 `FocusManager.addLateKeyEventHandler` 分发：页面级
/// `Shortcuts` 在焦点停在路由 [FocusScopeNode] 上时根本不在冒泡链里，收不到键
/// （见 `lib/core/utils/keyboard_focus.dart` 与 `back_navigation.dart`）。
///
/// [platform] 只给测试注入，默认取 [defaultTargetPlatform]。
bool isSearchShortcut(KeyEvent event, {TargetPlatform? platform}) {
  if (event is! KeyDownEvent) return false;
  if (event.logicalKey != LogicalKeyboardKey.keyF) return false;
  final keys = HardwareKeyboard.instance;
  if (keys.isShiftPressed || keys.isAltPressed) return false;
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.macOS => keys.isMetaPressed,
    _ => keys.isControlPressed,
  };
}

/// ⌘F 该不该交给「当前 tab」：只有 Shell 在栈顶时才生效。
///
/// 详情页 / 播放页 / 对话框 / 弹层菜单 / BottomSheet 都挂在同一个 Navigator 上，
/// 只要 `canPop()` 为真就说明上面还压着一层 —— 那些页面没有搜索框，静默忽略比
/// 穿透到下面的 Shell 更符合预期。
bool shouldHandleSearchShortcut(NavigatorState? navigator) =>
    navigator != null && !navigator.canPop();
