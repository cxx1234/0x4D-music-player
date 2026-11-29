/// 整页滚动详情页：「顶部大标题滚出去后显示顶栏标题」的判定，带回差。
///
/// [threshold] 是大标题开始被顶栏裁掉时的滚动偏移（由调用方按实测几何算出来，
/// 不是固定常量）。滚过它顶栏补上标题，往回滚到接近它时再撤掉，两个方向的
/// 阈值差 [hysteresis]，避免在临界点反复切换（标题反复淡入淡出）。
///
/// [currentlyShown] 传当前状态：只有一个方向满足条件时才翻转。
bool shouldShowTopBarTitle({
  required double offset,
  required double threshold,
  required bool currentlyShown,
  double hysteresis = 8,
}) {
  // 还没量到阈值：保持现状，不要在未知阈值上做切换。
  if (threshold <= 0) return currentlyShown;
  return currentlyShown
      // 已显示：滚回接近阈值才撤掉。
      ? offset > threshold - hysteresis
      // 未显示：滚过阈值后补上。
      : offset >= threshold;
}
