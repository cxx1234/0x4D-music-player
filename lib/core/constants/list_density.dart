import 'package:flutter/material.dart';

/// 歌曲列表的显示密度。
///
/// 行高同时被三处使用：行组件（`SongTile` / `ListItemTile` 的 `minTileHeight`）、
/// 列表的 `itemExtent`、`IndexScrollbar.itemExtent`。三处必须读**同一个值**，
/// 否则内容会整体偏移（历史上就是 `minTileHeight: 72` 与 `itemExtent: 56` 对齐
/// 出来的 8px 偏上）。所以这里定义唯一出处，任何地方都不要各写一个数。
///
/// 排版（[titleStyle] / [subtitleStyle] / [metaStyle]）也是唯一出处，但**与密度无关**：
/// 两档共用同一套 M3 字号，所以是静态方法，设置行等非列表组件也直接取用。
enum ListDensity {
  /// 标题 + 副标题两行，行高 64（= Flutter `ListTile` 的**两行 dense** 档）。
  ///
  /// `8 + 48 + 8 = 64`：M3 的 list spec 那套是 `8 + 56 + 8 = 72`，实机在桌面上
  /// 明显偏大（56 的正方形封面 + 两行字，行高是 macOS 音乐 App 曲目行的两倍多）。
  /// 收到 dense 档后封面 48、上下留 8，节奏不变、体积小一圈。
  /// 紧凑档 `8 + 32 + 8 = 48` 仍是同一套节奏。
  comfortable(rowHeight: 64, coverSize: 48, verticalPadding: 8),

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

  /// `ListTile.minVerticalPadding`：**行高的下界**。`SongTile` 把副标题塞进
  /// `title` 里，对 `ListTile` 而言是单行模式，行高取
  /// `max(rowHeight, 文本块高 + 2 × verticalPadding)`。舒适档给 8：M3 两行文本块
  /// 44（24 + 20）+ 16 = 60，仍低于 64；给 16 的话 44 + 32 = 76，行会被撑高。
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

  /// 封面圆角：按封面的 9% 等比缩放（56 → 5.0，32 → 2.9）。
  ///
  /// 不能写死：半径固定 6 时，封面从 44 长到 56，圆角的相对大小从 13.6% 掉到
  /// 10.7%，大封面看着就成了方角。44 配 6 相当于 13.6%，此后逐轮收到 12%、
  /// **9%**（大封面上更利落）。
  double get coverRadius => coverSize * 0.09;

  /// `ListTile.horizontalTitleGap`：**标题两侧**共用这一个值（Flutter 的实现是
  /// `titleStart = leading 宽 + gap`、`trailing 前也留 gap`），所以恒为 16。
  ///
  /// 想只加左侧间距**不能改它** —— 改了右边（标题 → 时长/菜单）也会跟着变宽。
  static const double horizontalTitleGap = 16;

  /// 列表标题：M3 `titleMedium`（16 / **w500** / 字距 +0.15 / 行高 1.5）+ `onSurface`。
  ///
  /// ⚠️ 刻意偏离 M3 的 list 角色（`ListTile` 默认用 `bodyLarge`，w400）：16/400 的标题
  /// 配 12 的副标题时层级只靠字号，桌面 1x 上偏弱；`titleMedium` 多出来的 w500 让标题
  /// 先立住，副标题再小一号，两档一眼就分得开。设置页用的是同一对（`OptionRowText`）。
  /// 紧凑档的「标题 · 副标题」单行也共用这一档。
  static TextStyle titleStyle(ThemeData theme) =>
      (theme.textTheme.titleMedium ?? const TextStyle()).copyWith(
        color: theme.colorScheme.onSurface,
      );

  /// 列表副标题：M3 `bodySmall`（12 / w400 / 字距 +0.4 / 行高 1.33），
  /// 颜色 `onSurfaceVariant`。
  ///
  /// ⚠️ 同样偏离 M3：`ListTile` 的 M3 默认副标题是 `bodyMedium`（14），但 body 阶梯
  /// 只隔 2pt、同为 w400，1x 桌面上 16/14 看起来是一个字号（此前实测就是这个观感）。
  /// 降到 `bodySmall` 后 16 : 12 = 1.33，才是桌面列表该有的两档差。
  static TextStyle subtitleStyle(ThemeData theme) =>
      (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );

  /// 行首序号 / 行尾时长等附属文字：M3 `labelSmall`（11 / w500 / 字距 +0.5 /
  /// 行高 1.45）+ `onSurfaceVariant`，即 `ListTile` 的 M3 默认
  /// leadingAndTrailingTextStyle。
  ///
  /// 11 也刚好让 [leadingSlotWidth]（24）装得下 3 位数；换成 14 的 `bodyMedium`
  /// 3 位数会溢出槽位被省略号截断。
  static TextStyle metaStyle(ThemeData theme) =>
      (theme.textTheme.labelSmall ?? const TextStyle()).copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );

  /// 序号 / 轨号槽位宽度：**两种密度一致（24）**。
  ///
  /// - 宽度只跟「最多几位数」有关，与行高无关。跟着密度变会让序号在切换档位时
  ///   左右跳（用户反馈的"宽版数字更靠右"）。
  /// - 槽位内的数字**居中**（2026-12-06 由右对齐改来）：槽宽固定，所以封面位置
  ///   与位数无关；居中只是让 1–3 位数的视觉重心一致。
  /// - 24 装得下 3 位数（`metaStyle` 的 `labelSmall` 11pt，3 位数约 20px）。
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
