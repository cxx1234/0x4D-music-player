import 'package:flutter/material.dart';

import '../core/constants/list_density.dart';
import '../core/services/service_locator.dart';

/// 订阅「列表密度」设置的局部作用域：密度一变只重建 [builder] 的产物。
///
/// 不要指望「设置变了 → 上层整树重建 → 列表跟着重建」：
/// `ShellPage._pageFor` 给保活页用的是 `const ArtistsPage()` 这类 **const 实例**，
/// 父级重建传下来的还是同一个 widget 对象，`Element.updateChild` 会走
/// `child.widget == newWidget` 短路，State 根本不会 build —— 表现就是
/// 「改完密度，歌手页不刷新，音乐库刷新」。详见 `docs/Pitfalls.md` C21。
class ListDensityBuilder extends StatelessWidget {
  const ListDensityBuilder({super.key, required this.builder});

  /// 用当前密度构建列表；`itemExtent` 与行组件的 `density` 必须都来自这里。
  final Widget Function(BuildContext context, ListDensity density) builder;

  @override
  Widget build(BuildContext context) {
    // 初始化完成前（例如音乐库首次构建、骨架屏）用默认档 ——
    // 这里读 `ServiceLocator.settings` 会抛 StateError。
    if (!ServiceLocator.isReady)
      return builder(context, ListDensity.comfortable);
    return ValueListenableBuilder<ListDensity>(
      valueListenable: ServiceLocator.settings.listDensityNotifier,
      builder: (context, density, _) => builder(context, density),
    );
  }
}
