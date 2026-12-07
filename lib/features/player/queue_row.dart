import 'package:flutter/material.dart';

import '../../core/constants/list_density.dart';
import '../../core/database/database.dart';
import '../../widgets/row_drag_handle.dart';
import '../../widgets/song_tile.dart';

/// 播放队列的一行。
///
/// 队列**不显示封面**（右栏很窄），行首那个槽位轮着承担四种角色：勾选框（删除模式）
/// / 拖拽把手（排序模式）/ 播放图标（当前项）/ 序号。
///
/// ⚠️ key 必须由调用方给到 **[QueueRow] 本身**：`ReorderableListView` 读的是
/// **条目本身**的 key（内部 `item.key!`），塞进里面的 `SongTile` 不算数，会直接抛
/// 「Every item of ReorderableListView must have a key」。以前这一层是 `Opacity`，
/// 排序一打开就崩。
class QueueRow extends StatelessWidget {
  const QueueRow({
    super.key,
    required this.song,
    required this.index,
    required this.isCurrent,
    required this.isPlaying,
    this.isDimmed = false,
    this.deleteMode = false,
    this.reorderMode = false,
    this.selected = false,
    this.onTap,
    this.onSelectedChanged,
    this.onSecondaryTap,
  });

  final Song song;

  /// 显示位置（0 基）：序号 = `index + 1`，拖拽也用这个位置。
  final int index;
  final bool isCurrent;
  final bool isPlaying;

  /// 随机模式下已播部分置灰淡出（Apple Music 风格）。
  final bool isDimmed;
  final bool deleteMode;
  final bool reorderMode;
  final bool selected;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onSelectedChanged;
  final void Function(BuildContext rowContext)? onSecondaryTap;

  /// 队列固定紧凑档，与列表 `itemExtent` 同源。
  static const ListDensity density = ListDensity.queue;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isDimmed ? 0.45 : 1.0,
      child: SongTile(
        song: song,
        density: density,
        isCurrentSong: isCurrent,
        // 队列行以 leading（播放图标/序号）指示当前项、且不显示封面，
        // 故 isPlaying 实际不参与绘制；仍按统一约定传入。
        isPlaying: isPlaying,
        // 行首已经在指示当前项，行尾不再重复放音量图标。
        showCurrentIndicator: false,
        // 排序/删除模式下关掉右键：那两个模式里行上的手势已经是拖拽/勾选。
        contextMenuEnabled: !deleteMode && !reorderMode,
        onTap: onTap,
        onSecondaryTap: onSecondaryTap == null
            ? null
            : (rowContext, _) => onSecondaryTap!(rowContext),
        leading: _buildLeading(context),
      ),
    );
  }

  Widget _buildLeading(BuildContext context) {
    if (deleteMode) {
      return Checkbox(
        value: selected,
        onChanged: (checked) => onSelectedChanged?.call(checked ?? false),
      );
    }
    if (reorderMode) {
      return ReorderableDragStartListener(
        index: index,
        child: RowDragHandle(
          width: density.leadingSlotWidth,
          height: density.leadingSlotHeight,
        ),
      );
    }
    final theme = Theme.of(context);
    return SizedBox(
      width: density.leadingSlotWidth,
      height: density.leadingSlotHeight,
      child: Align(
        alignment: Alignment.center,
        child: isCurrent
            ? Icon(
                Icons.play_arrow_rounded,
                color: theme.colorScheme.primary,
                size: 20,
              )
            : Text(
                '${index + 1}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // 与 SongTile 的序号同档：M3 `labelSmall`，11pt 才装得进 24 的槽位。
                style: ListDensity.metaStyle(theme),
              ),
      ),
    );
  }
}
