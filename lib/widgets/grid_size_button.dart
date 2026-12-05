import 'package:flutter/material.dart';

import '../core/constants/grid_size.dart';
import '../core/constants/motion.dart';
import '../core/services/service_locator.dart';
import '../l10n/enum_labels.dart';
import '../l10n/l10n.dart';

/// 专辑 / 播放列表工具栏里的「网格大小」入口：弹出四档，当前档打勾。
///
/// 与设置 › 外观 › 网格大小是同一份设置（`gridSizeNotifier`），两处改哪边都
/// 立刻生效；菜单（macOS「显示」）是第三个入口。
///
/// 不用 `MenuMorphRoute`：这个按钮在页面顶部，`PopupMenuButton` 的空间足够，
/// 与音乐库排序菜单同一套观感即可（容器变换是给「底部弹起」场景的）。
class GridSizeButton extends StatelessWidget {
  const GridSizeButton({super.key});

  @override
  Widget build(BuildContext context) {
    // 初始化完成前（如启动错误页）不渲染，避免 ServiceLocator 抛错。
    if (!ServiceLocator.isReady) return const SizedBox.shrink();

    return ValueListenableBuilder<GridSize>(
      valueListenable: ServiceLocator.settings.gridSizeNotifier,
      builder: (context, current, _) => PopupMenuButton<GridSize>(
        popUpAnimationStyle: kPopupMenuAnimationStyle,
        tooltip: context.l10n.settingsGridSizeTitle,
        icon: const Icon(Icons.grid_view),
        // 默认 iconTheme.color 是固定纯黑/纯白（M2 遗留），显式跟随主题。
        iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
        onSelected: ServiceLocator.settings.setGridSize,
        itemBuilder: (context) => [
          for (final size in GridSize.values)
            CheckedPopupMenuItem<GridSize>(
              value: size,
              checked: size == current,
              child: Text(size.label(context.l10n)),
            ),
        ],
      ),
    );
  }
}
