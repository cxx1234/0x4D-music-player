import 'package:flutter/material.dart';

/// 歌曲列表的显示密度。
///
/// 行高同时被三处使用：行组件（`SongTile` / `ListItemTile` 的 `minTileHeight`）、
/// 列表的 `itemExtent`、`IndexScrollbar.itemExtent`。三处必须读**同一个值**，
/// 否则内容会整体偏移（历史上就是 `minTileHeight: 72` 与 `itemExtent: 56` 对齐
/// 出来的 8px 偏上）。所以这里定义唯一出处，任何地方都不要各写一个数。
enum ListDensity {
  /// 标题 + 副标题两行，行高 72（历史默认值）。
  ///
  /// `8 + 56 + 8 = 72`：M3 的 list spec 里，两行项的行首图片是 56×56、上下各留 8；
  /// 紧凑档 `8 + 32 + 8 = 48` 也是同一套节奏。改行高时 leading 要跟着
  /// `rowHeight − 16` 走，别让留白比 8 更大。
  comfortable(rowHeight: 72, coverSize: 56, verticalPadding: 16),

  /// 单行「标题 · 歌手/专辑」，行高 48。
  compact(rowHeight: 48, coverSize: 32, verticalPadding: 4);

  const ListDensity({
    required this.rowHeight,
    required this.coverSize,
    required this.verticalPadding,
  });

  /// 列表行高（逻辑像素）。
  final double rowHeight;

  /// 行首封面 / 头像边长。
  final double coverSize;

  /// `ListTile.minVerticalPadding`。
  final double verticalPadding;

  bool get isCompact => this == ListDensity.compact;

  /// 播放队列固定使用紧凑档（2026-12-04）。
  ///
  /// 队列是密集操作列表（动辄几十上百行，且不展示封面），一行一首更接近
  /// 曲目表；不随「设置 › 外观 › 列表密度」变化。
  static const ListDensity queue = compact;

  /// 专辑详情歌曲区固定使用紧凑档（2026-12-04）。
  ///
  /// 该列表是碟/轨序，一行一首更接近曲目表；行数少（10–30），不随
  /// 「设置 › 外观 › 列表密度」变化；其它列表仍读用户设置值。
  static const ListDensity albumDetail = compact;

  /// 行高亮 / 悬停底色块的圆角（当前播放行、鼠标悬停行）。
  ///
  /// M3 的 token（`md.comp.list.list-item.container.shape`）是 `corner.none`，也就是
  /// 方角；这里刻意改成圆角，取 M3 `shape.corner.small` 的 **8** —— 也是本项目里
  /// 出现最多的圆角（横幅、提示块、色块等）。
  double get highlightRadius => 8;

  /// 行首**圆形文字头像**的直径（歌手列表）。
  ///
  /// M3 的 list item 里，leading 是**图片**时 56×56、是**头像**时 40×40 —— 两者不是
  /// 同一个尺寸，所以不能跟着 `coverSize` 走。紧凑档保持 32（48 的行里才有 8 的留白；
  /// 40 只剩 4，头像会顶满整行）。
  double get avatarSize => isCompact ? 32 : 40;

  /// 封面圆角：按封面的 14% 等比缩放（56 → 7.8，32 → 4.5）。
  ///
  /// 不能写死：半径固定 6 时，封面从 44 长到 56，圆角的相对大小从 13.6% 掉到
  /// 10.7%，大封面看着就成了方角。14% 正好复现以前 44 配 6 的比例。
  double get coverRadius => coverSize * 0.14;

  /// `ListTile.horizontalTitleGap`：**标题两侧**共用这一个值（Flutter 的实现是
  /// `titleStart = leading 宽 + gap`、`trailing 前也留 gap`），所以恒为 16。
  ///
  /// 想只加左侧间距**不能改它** —— 改了右边（标题 → 时长/菜单）也会跟着变宽。
  static const double horizontalTitleGap = 16;

  /// 列表标题排版：15 / w500 / 字距 0 / 行高 1.25（行盒 18.75）。
  ///
  /// M3 的 `bodyLarge` 是 16 / w400 / 字距 +0.5 / 行高 1.5（`englishLike2021`，
  /// 24 的行盒）—— 那是阅读型正文的参数。列表是密集数据：两行文本块一度有 40，
  /// 在 72 的行里比封面还高，看着又空又散。收字号、加半级重、去掉正字距、压行高
  /// 之后文本块约 34，`封面 : 文本块` 从 1.1 提到 1.65，封面才成为行的主导元素。
  TextStyle titleStyle(ThemeData theme) =>
      (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        height: 1.25,
      );

  /// 列表副标题排版：12.5 / 字距 0 / 行高 1.2（行盒 15），颜色走 onSurfaceVariant。
  TextStyle subtitleStyle(ThemeData theme) =>
      (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
        fontSize: 12.5,
        letterSpacing: 0,
        height: 1.2,
        color: theme.colorScheme.onSurfaceVariant,
      );

  /// 序号 / 轨号槽位宽度：**两种密度一致（24）**。
  ///
  /// - 宽度只跟「最多几位数」有关，与行高无关。跟着密度变会让序号在切换档位时
  ///   左右跳（用户反馈的"宽版数字更靠右"）。
  /// - 槽位内的数字**居中**（2026-12-06 由右对齐改来）：槽宽固定，所以封面位置
  ///   与位数无关；居中只是让 1–3 位数的视觉重心一致。
  /// - 24 装得下 3 位数（bodySmall 约 20px）。
  double get leadingSlotWidth => 24;

  /// 槽位高度：与行高匹配（舒适 32 / 紧凑 28）。
  double get leadingSlotHeight => isCompact ? 28 : 32;

  /// 从持久化名恢复；未知值回退到 [comfortable]（老配置无此键）。
  static ListDensity fromName(String? name) {
    if (name == null) return comfortable;
    return ListDensity.values.firstWhere(
      (e) => e.name == name,
      orElse: () => comfortable,
    );
  }
}
