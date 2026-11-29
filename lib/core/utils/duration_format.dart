/// 详情块总时长：歌曲时长求和 + 本地化文案。
///
/// 单位文案属于界面文案，按 docs/I18n.md 走 ARB（`durationMinutes` /
/// `durationHours` / `durationHoursMinutes`）；`m:ss` 这种纯数字格式见
/// `display_format.dart` 的 `formatDurationMs`。
library;

import '../database/database.dart';
import '../../l10n/app_localizations.dart';

/// 一组歌曲的总时长（毫秒）；`durationMs` 为空的曲目按 0 计。
int songsTotalDurationMs(Iterable<Song> songs) =>
    songs.fold(0, (sum, song) => sum + (song.durationMs ?? 0));

/// 总时长（毫秒）→ 本地化文本：`43 分钟` / `1 小时` / `1 小时 12 分钟`。
///
/// 不足 1 分钟按 1 分钟计（不显示「0 分钟」）；无有效时长返回 null，调用方隐藏。
String? formatLocalizedDuration(AppLocalizations l10n, int? totalMs) {
  if (totalMs == null || totalMs <= 0) return null;
  final rounded = (totalMs / 60000).round();
  final minutes = rounded < 1 ? 1 : rounded;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return l10n.durationMinutes(rest);
  if (rest == 0) return l10n.durationHours(hours);
  return l10n.durationHoursMinutes(hours, rest);
}

/// 详情块信息行：`12 首歌曲 · 43 分钟`；没有有效时长时只显示数量。
String detailInfoLabel(AppLocalizations l10n, Iterable<Song> songs) {
  final count = l10n.albumSongCount(songs.length);
  final duration = formatLocalizedDuration(l10n, songsTotalDurationMs(songs));
  return duration == null ? count : '$count · $duration';
}
