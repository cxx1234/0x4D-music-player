import 'package:flutter/widgets.dart';

/// 全局路由观察器：供需要感知「被上层路由覆盖 / 重新可见」的组件
/// （如 [DetailTopBar] 上报 actions 宽度）订阅。
final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

/// 把「还能不能返回」上报给原生菜单（「前往 › 返回」的置灰状态）。
///
/// `Navigator.canPop()` 只有 Navigator 自己知道，且随 push / pop 变化 —— 用观察器
/// 把每次变化推出去，菜单项才不会永远可点。
///
/// 弹层路由（Dialog / PopupMenu / BottomSheet）也算一层：它们开着时「返回」应该
/// 可点（点了就是关掉它），与 `popTopRoute` 的行为一致。
class CanGoBackObserver extends NavigatorObserver {
  CanGoBackObserver(this.onChanged);

  final void Function(bool canGoBack) onChanged;

  void _sync() {
    final nav = navigator;
    if (nav == null) return;
    onChanged(nav.canPop());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _sync();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _sync();
}
