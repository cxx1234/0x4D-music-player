/// 封面网格的尺寸档位（设置 › 外观 › 网格大小）。
///
/// 只影响**专辑页**与**播放列表页**的 `CoverCard` 网格；歌手详情页的专辑横向
/// 轨道固定 180 宽，是 hero 版式的一部分，不跟随。列表页（歌曲行）读
/// `ListDensity`，与这里互不影响。
///
/// ⚠️ 最小窗口（640）下内容宽约 517，`medium` 及以上都只放得下 2 列 ——
/// 大档之间的差别要窗口更宽才看得出来（见 `docs/UI-Rules.md` §4.3）。
enum GridSize {
  /// 小：一屏尽量多列（超宽屏最多 12 列）。
  small(maxCrossAxisExtent: 200, maxCrossAxisCount: 12),

  /// 中：历史默认（2026-12-05 之前写死 260 / 8）。
  medium(maxCrossAxisExtent: 260, maxCrossAxisCount: 8),

  /// 大：封面明显变大，列数上限收到 6。
  large(maxCrossAxisExtent: 340, maxCrossAxisCount: 6),

  /// 超大：给大屏收藏党，最多 5 列（1440 窗口会掉到 3 列 ~428 宽）。
  extraLarge(maxCrossAxisExtent: 460, maxCrossAxisCount: 5);

  const GridSize({
    required this.maxCrossAxisExtent,
    required this.maxCrossAxisCount,
  });

  /// 每格目标最大宽度：`SliverGridDelegateWithClampedExtent` 用它反推列数。
  final double maxCrossAxisExtent;

  /// 列数上限：防止超宽窗口把格子排得过密（小档更容易触发这个上限）。
  final int maxCrossAxisCount;

  /// 从持久化名恢复；未知值 / 老配置缺键 → [medium]（= 升级前的观感）。
  static GridSize fromName(String? name) {
    if (name == null) return medium;
    return GridSize.values.firstWhere(
      (e) => e.name == name,
      orElse: () => medium,
    );
  }
}
