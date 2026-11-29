/// 整页滚动详情页：「顶部大标题滚出去后显示顶栏标题」的判定，带回差。
///
/// [headerExtent] 是顶部大标题块（含内边距）在滚动内容里的高度，阈值取它的
/// [revealRatio] 倍：1.0 是大标题完全滚出才补标题，0.5 则滚出一半就补。往回滚到
/// 接近阈值时再撤掉，两个方向的阈值差 [hysteresis]，避免在临界点反复切换。
///
/// [currentlyShown] 传当前状态：只有一个方向满足条件时才翻转。
bool shouldShowTopBarTitle({
  required double offset,
  required double headerExtent,
  required bool currentlyShown,
  double revealRatio = 1,
  double hysteresis = 8,
}) {
  // 还没量到大标题高度：保持现状，不要在未知阈值上做切换。
  if (headerExtent <= 0) return currentlyShown;
  final threshold = headerExtent * revealRatio;
  return currentlyShown
      // 已显示：滚回接近阈值才撤掉。
      ? offset > threshold - hysteresis
      // 未显示：滚过阈值后补上。
      : offset >= threshold;
}
