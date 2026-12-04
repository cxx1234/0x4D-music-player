/// 歌曲列表的显示密度。
///
/// 行高同时被三处使用：行组件（`SongTile` / `ListItemTile` 的 `minTileHeight`）、
/// 列表的 `itemExtent`、`IndexScrollbar.itemExtent`。三处必须读**同一个值**，
/// 否则内容会整体偏移（历史上就是 `minTileHeight: 72` 与 `itemExtent: 56` 对齐
/// 出来的 8px 偏上）。所以这里定义唯一出处，任何地方都不要各写一个数。
enum ListDensity {
  /// 标题 + 副标题两行，行高 72（历史默认值）。
  comfortable(rowHeight: 72, coverSize: 44, verticalPadding: 16),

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

  /// 封面圆角：小封面配更小的圆角才不会显钝。
  double get coverRadius => isCompact ? 4 : 6;

  /// 行内可见的水平间距：行首各元素之间、以及封面到标题。
  ///
  /// 带序号的列表（专辑详情 / 播放列表详情）的「序号 → 封面」直接用它。
  /// 紧凑档封面只有 32、行又矮，沿用 16 时文字会贴住封面，所以补到 24。
  double get titleGap => isCompact ? 24 : 16;

  /// `ListTile.horizontalTitleGap`：**标题两侧**共用这一个值（Flutter 的实现是
  /// `titleStart = leading 宽 + gap`、`trailing 前也留 gap`），所以恒为 16。
  ///
  /// 想只加左侧间距**不能改它** —— 改了右边（标题 → 时长/菜单）也会跟着变宽。
  static const double horizontalTitleGap = 16;

  /// 行首块尾部的额外留白：只把左侧间距补到 [titleGap]，右侧保持
  /// [horizontalTitleGap]。紧凑档 = 24 - 16 = 8。
  double get leadingEndPadding => titleGap - horizontalTitleGap;

  /// 序号 / 轨号槽位宽度：**两种密度一致（28）**。
  ///
  /// - 宽度只跟「最多几位数」有关，与行高无关。跟着密度变会让右对齐的序号在
  ///   切换档位时左右跳（用户反馈的"宽版数字更靠右"）。
  /// - 取 28 而不是更宽：序号右对齐，槽宽直接决定它左侧的空当（行内边距 16 之外
  ///   还有 28 − 字形宽 ≈ 11px）；28 仍装得下 3 位数（bodySmall 约 20px）。
  double get leadingSlotWidth => 28;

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
