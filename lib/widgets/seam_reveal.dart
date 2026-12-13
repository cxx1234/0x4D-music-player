import 'package:flutter/widgets.dart';

/// 面板切换的接缝裁剪：新旧两块**共用一条竖线**，一块被另一块推走。
///
/// 为什么不用交叉淡入：播放页的歌词 / 队列面板都不铺底色（页面底片透上来），
/// 两层同时半透明时两套文字会叠在一起。按接缝裁剪后，任何一帧每片像素只属于
/// 一块面板 —— 既没有重叠，中间也不会露出底片。
///
/// 分工是**固定**的，不随"谁在前台"翻转：底层（歌词）永远拿接缝左侧，覆盖层
/// （队列）永远拿右侧并从右边推进来。这样 0 → 1 与 1 → 0 共用同一套几何，
/// 动画中途反向也不会跳。
class SeamRevealClipper extends CustomClipper<Rect> {
  const SeamRevealClipper({required this.progress, required this.overlay});

  /// 覆盖层已经占住的宽度比例（0 = 还没进来，1 = 铺满）。
  final double progress;

  /// true = 覆盖层（队列，接缝右侧）；false = 底层（歌词，接缝左侧）。
  final bool overlay;

  /// 接缝位置：从左往右推进。
  double seamX(double width) => width * (1 - progress.clamp(0.0, 1.0));

  @override
  Rect getClip(Size size) {
    final seam = seamX(size.width);
    return overlay
        ? Rect.fromLTRB(seam, 0, size.width, size.height)
        : Rect.fromLTRB(0, 0, seam, size.height);
  }

  @override
  bool shouldReclip(SeamRevealClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.overlay != overlay;
}
