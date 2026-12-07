import 'package:flutter/material.dart';

import '../core/constants/grid_size.dart';
import '../core/services/service_locator.dart';

/// 订阅「网格大小」设置的局部作用域：档位一变只重建 [builder] 的产物。
///
/// 与 [ListDensityBuilder] 同一个理由：`ShellPage` 给保活页缓存的是同一个 widget
/// 实例，上层整树重建会被 identical-widget 短路，页面根本不会 build
/// （见 `docs/Pitfalls.md` C21）。所以网格必须自己订阅 notifier。
class GridSizeBuilder extends StatelessWidget {
  const GridSizeBuilder({super.key, required this.builder});

  /// 用当前档位构建网格；`gridDelegate` 的 `maxCrossAxisExtent` /
  /// `maxCrossAxisCount` 与封面解码尺寸都必须来自这里。
  final Widget Function(BuildContext context, GridSize size) builder;

  @override
  Widget build(BuildContext context) {
    // 初始化完成前（骨架屏）用默认档，避免 ServiceLocator 抛错。
    if (!ServiceLocator.isReady) return builder(context, GridSize.medium);
    return ValueListenableBuilder<GridSize>(
      valueListenable: ServiceLocator.settings.gridSizeNotifier,
      builder: (context, size, _) => builder(context, size),
    );
  }
}
