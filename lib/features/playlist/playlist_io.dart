import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../core/services/service_locator.dart';
import '../../core/utils/logger.dart';
import '../../core/utils/m3u.dart';
import '../../core/utils/m3u_match.dart';

/// 构建播放列表的 UTF-8 M3U8 字节内容（供 `file_picker` 的 `saveFile` 写入），
/// 返回 (字节内容, 歌曲数)。
///
/// 仅包含当前可用的歌曲（与播放列表现行语义一致）。
Future<({Uint8List bytes, int count})> buildPlaylistM3u8(int playlistId) async {
  final songs = await ServiceLocator.songRepo.getSongsInPlaylist(playlistId);
  final bytes = Uint8List.fromList(utf8.encode(buildM3u8(songs)));
  return (bytes: bytes, count: songs.length);
}

/// 把播放列表导出为 UTF-8 M3U8 写入 [filePath]，返回导出的歌曲数。
///
/// 仅导出当前可用的歌曲（与播放列表现行语义一致）。
Future<int> exportPlaylistToFile(int playlistId, String filePath) async {
  final songs = await ServiceLocator.songRepo.getSongsInPlaylist(playlistId);
  try {
    await File(filePath).writeAsString(buildM3u8(songs), encoding: utf8);
  } catch (e, s) {
    AppLogger.error('M3U', 'Export failed: $filePath', e, s);
    rethrow;
  }
  return songs.length;
}

/// 从 [filePath] 导入 M3U/M3U8，按「路径 → 名称 → 元数据」分级匹配库中歌曲。
///
/// 只为文件里的每条路径找出对应的**库中已有行**，不新增歌曲行、不改动文件。
/// 匹配规则见 `matchM3uEntries`：跨设备路径不同时靠文件名与标签命中。
Future<M3uMatchReport> importM3uFromFile(String filePath) async {
  List<int> bytes;
  try {
    bytes = await File(filePath).readAsBytes();
  } catch (e, s) {
    AppLogger.error('M3U', 'Import failed: $filePath', e, s);
    rethrow;
  }
  // 容错解码：非法 UTF-8 字节替换为 U+FFFD，避免解析崩溃。
  final content = utf8.decode(bytes, allowMalformed: true);
  final entries = parseM3u(content);

  // 一次取全库可用歌曲在内存建索引：替代逐条 SELECT，也顺带保证已删除文件
  // （is_available = 0）不会被导入。
  final library = await ServiceLocator.songRepo.getAvailableSongs();
  final report = matchM3uEntries(
    entries: entries,
    library: library,
    baseDir: p.dirname(filePath),
    homeDir: Platform.environment['HOME'],
  );

  AppLogger.info(
    'M3U',
    'Import matched ${report.matches.length}/${report.total}: '
        'path=${report.matchedByPath}, metadata=${report.matchedByMetadata}, '
        'duplicates=${report.duplicates}, skipped=${report.skipped} '
        '(notFound=${report.skippedNotFound}, '
        'ambiguous=${report.skippedAmbiguous})',
  );
  for (final match in report.matches) {
    // 非路径命中值得留痕：它能解释「为什么这首歌来自另一个路径」。
    if (match.tier == M3uMatchTier.path) continue;
    AppLogger.debug(
      'M3U',
      'Matched by ${match.tier.name}: ${match.entry.path} -> '
          '${match.song.filePath}',
    );
  }
  _logUnmatched(report);
  return report;
}

/// 单次导入最多列出这么多条未匹配明细，避免几千首的歌单把日志刷爆。
const _maxLoggedMisses = 20;

/// 逐条记录未匹配的路径，让「少了几首」在日志里可查、可对照。
void _logUnmatched(M3uMatchReport report) {
  if (report.misses.isEmpty) return;
  final count = report.misses.length;
  final listed = count > _maxLoggedMisses ? _maxLoggedMisses : count;
  AppLogger.warning(
    'M3U',
    'Import skipped $count ${count == 1 ? 'entry' : 'entries'}; listing $listed:',
  );
  for (final miss in report.misses.take(_maxLoggedMisses)) {
    AppLogger.warning(
      'M3U',
      '  skipped [${miss.reason.name}] ${_describe(miss)}',
    );
  }
  final hidden = count - listed;
  if (hidden > 0) {
    AppLogger.warning('M3U', '  ...and $hidden more skipped entries');
  }
}

/// 未匹配条目的可读描述：标签（若有）、时长（若有）、解析后的路径。
///
/// 路径在磁盘上存在却没进库时额外标注一句 —— 这是最常见也最可修的情况
/// （文件夹加过但还没扫描）。
String _describe(M3uMiss miss) {
  final parts = <String>[];
  final label = miss.entry.label;
  if (label != null) parts.add('"$label"');
  if (miss.entry.durationSeconds > 0) {
    parts.add('${miss.entry.durationSeconds}s');
  }
  if (miss.reason == M3uMissReason.ambiguous && miss.candidates > 1) {
    parts.add('${miss.candidates} candidates');
  }
  parts.add(miss.resolvedPath);
  if (miss.reason == M3uMissReason.notFound &&
      File(miss.resolvedPath).existsSync()) {
    parts.add('file exists but is not in the library (rescan?)');
  }
  return parts.join(' | ');
}
