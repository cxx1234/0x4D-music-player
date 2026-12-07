import 'package:flutter/material.dart';

/// 排序模式下行首那块「拖拽把手」的样子：定宽定高的盒子里居中一个 `drag_indicator`。
///
/// **不带手势** —— 命中区由调用方决定：播放队列把槽位包进
/// `ReorderableDragStartListener`，播放列表详情则是整行可拖。两边共用这一份外观，
/// 免得图标、尺寸、颜色各写一套。
class RowDragHandle extends StatelessWidget {
  const RowDragHandle({
    super.key,
    required this.width,
    required this.height,
    this.iconSize = 20,
  });

  final double width;
  final double height;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Center(
        child: Icon(
          Icons.drag_indicator,
          size: iconSize,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
