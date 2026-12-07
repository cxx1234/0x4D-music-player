import 'dart:io' show Platform;

import 'package:path/path.dart' as p;

import '../database/database.dart';
import 'm3u.dart';

/// 一条 M3U 条目的命中层级，越靠前证据越强。
enum M3uMatchTier {
  /// 路径字符串完全相等。
  path,

  /// 归一化后的路径相等（macOS / Windows 下大小写不敏感）。
  normalizedPath,

  /// 去掉扩展名后的「父目录名 + 文件名」相同：换容器（flac ↔ m4a）仍可命中。
  name,

  /// 元数据指纹相同（`#EXTINF` 的 `Artist - Title` + 时长）：跨格式的主力。
  metadata,
}

/// 一条命中记录。
class M3uMatch {
  final M3uEntry entry;
  final Song song;
  final M3uMatchTier tier;

  const M3uMatch({required this.entry, required this.song, required this.tier});
}

/// 未命中的原因。
enum M3uMissReason {
  /// 每一级都没有候选：库中确实没有这一条。
  notFound,

  /// 有候选但无法唯一确定（例如同名的多首不同歌曲），按约定不猜。
  ambiguous,
}

/// 一条未命中记录——用来回答「到底哪几首被忽略了」。
class M3uMiss {
  final M3uEntry entry;

  /// 解析后的绝对路径（相对路径已按 m3u 所在目录拼接）。
  final String resolvedPath;

  final M3uMissReason reason;

  /// 判为歧义时的候选数；未找到任何候选时为 0。
  final int candidates;

  const M3uMiss({
    required this.entry,
    required this.resolvedPath,
    required this.reason,
    required this.candidates,
  });
}

/// 整份 M3U 的匹配报告。
class M3uMatchReport {
  /// 命中的条目，按文件顺序去重（同一首歌只保留首次命中）。
  final List<M3uMatch> matches;

  /// 未命中的条目，保留文件顺序与原始路径。
  final List<M3uMiss> misses;

  /// 文件中的路径条目总数。
  final int total;

  /// 文件内重复出现、已跳过的条目数。
  final int duplicates;

  const M3uMatchReport({
    required this.matches,
    required this.misses,
    required this.total,
    required this.duplicates,
  });

  List<Song> get songs => [for (final match in matches) match.song];

  /// 靠路径（精确或归一化）命中的条目数。
  int get matchedByPath => matches
      .where(
        (m) =>
            m.tier == M3uMatchTier.path ||
            m.tier == M3uMatchTier.normalizedPath,
      )
      .length;

  /// 靠名称或元数据命中的条目数——这些歌在本机的路径与 m3u 里不同。
  int get matchedByMetadata => matches.length - matchedByPath;

  /// 没有匹配到任何库中歌曲的条目数（不含重复项）。
  int get skipped => misses.length;

  /// 未命中里「库中没有候选」的条数。
  int get skippedNotFound =>
      misses.where((m) => m.reason == M3uMissReason.notFound).length;

  /// 未命中里「有候选但无法唯一确定」的条数。
  int get skippedAmbiguous =>
      misses.where((m) => m.reason == M3uMissReason.ambiguous).length;
}

/// 按「路径 → 归一化路径 → 目录+文件名 → 元数据」分级匹配 m3u 条目。
///
/// 每一级只在候选唯一（或确认是同一首歌的多份拷贝）时命中，绝不靠猜测：
/// 拿不准就落到下一级，最后计入未匹配。库中不可用的歌曲（文件已删）不参与匹配。
///
/// [caseInsensitivePaths] 默认按当前平台推断（macOS / Windows 大小写不敏感），
/// 测试可显式指定。
M3uMatchReport matchM3uEntries({
  required List<M3uEntry> entries,
  required List<Song> library,
  required String baseDir,
  String? homeDir,
  bool? caseInsensitivePaths,
}) {
  final caseInsensitive =
      caseInsensitivePaths ?? (Platform.isMacOS || Platform.isWindows);

  final byExactPath = <String, Song>{};
  final byPathKey = <String, Song>{};
  final byName = <String, List<Song>>{};
  final byLabel = <String, List<Song>>{};
  final byArtistTitle = <String, List<Song>>{};
  final byTitle = <String, List<Song>>{};

  for (final song in library) {
    if (song.isAvailable != 1) continue;

    byExactPath[song.filePath] = song;
    byPathKey.putIfAbsent(
      _pathKey(song.filePath, caseInsensitive: caseInsensitive),
      () => song,
    );

    _add(byName, _nameKeyOfPath(song.filePath), song);
    _add(byLabel, normalizeMatchText(_labelOf(song)), song);
    _add(byTitle, normalizeMatchText(song.title), song);

    final artist = normalizeMatchText(song.artist);
    if (artist.isNotEmpty) {
      _add(byArtistTitle, '$artist|${normalizeMatchText(song.title)}', song);
    }
  }

  final matches = <M3uMatch>[];
  final misses = <M3uMiss>[];
  final seenSongIds = <int>{};
  final seenPaths = <String>{};
  var duplicates = 0;

  for (final entry in entries) {
    final resolved = resolveM3uPath(entry.path, baseDir, homeDir: homeDir);
    // 同一条目在文件里重复出现只处理第一次：无论命中与否，重复项都不该
    // 影响「导入了几首」和「缺了哪几首」。
    final isRepeatedPath = !seenPaths.add(resolved);

    final outcome = _matchEntry(
      entry: entry,
      resolved: resolved,
      caseInsensitive: caseInsensitive,
      byExactPath: byExactPath,
      byPathKey: byPathKey,
      byName: byName,
      byLabel: byLabel,
      byArtistTitle: byArtistTitle,
      byTitle: byTitle,
    );

    final match = outcome.match;
    if (match == null) {
      if (isRepeatedPath) {
        duplicates++;
        continue;
      }
      misses.add(
        M3uMiss(
          entry: entry,
          resolvedPath: resolved,
          reason: outcome.miss,
          candidates: outcome.candidates,
        ),
      );
      continue;
    }

    // 不同路径也可能指向同一首歌（换过容器/改过名），同样只收一次。
    if (!seenSongIds.add(match.song.id)) {
      duplicates++;
      continue;
    }
    matches.add(match);
  }

  return M3uMatchReport(
    matches: matches,
    misses: misses,
    total: entries.length,
    duplicates: duplicates,
  );
}

/// 元数据比较用的归一化：小写、折叠空白、去掉常见标点。
///
/// 只抹平打标工具/编码器带来的表面差异；`-` 刻意保留，因为 `Artist - Title`
/// 的分隔符两侧都要参与比较。
String normalizeMatchText(String? text) {
  if (text == null) return '';
  final lowered = text
      .toLowerCase()
      .replaceAll(RegExp(r'[\s\u3000]+'), ' ')
      .trim();
  return lowered.replaceAll(
    RegExp(r'''[.,!?;:'"()\[\]{}<>《》〈〉「」『』、，。！？；：]'''),
    '',
  );
}

_Outcome _matchEntry({
  required M3uEntry entry,
  required String resolved,
  required bool caseInsensitive,
  required Map<String, Song> byExactPath,
  required Map<String, Song> byPathKey,
  required Map<String, List<Song>> byName,
  required Map<String, List<Song>> byLabel,
  required Map<String, List<Song>> byArtistTitle,
  required Map<String, List<Song>> byTitle,
}) {
  final exact = byExactPath[resolved] ?? byExactPath[entry.path];
  if (exact != null) {
    return _matched(entry, exact, M3uMatchTier.path);
  }

  final normalized =
      byPathKey[_pathKey(resolved, caseInsensitive: caseInsensitive)];
  if (normalized != null) {
    return _matched(entry, normalized, M3uMatchTier.normalizedPath);
  }

  // 走到这里说明没有任何一级能唯一确定，最终原因由下面累积：
  // 某一级出现过多个候选就是「歧义」，否则是「库中没有」。
  var miss = M3uMissReason.notFound;
  var candidates = 0;
  void noteCandidates(int found) {
    if (found <= 1) return;
    miss = M3uMissReason.ambiguous;
    if (found > candidates) candidates = found;
  }

  final byNameResult = _select(
    byName[_nameKeyOfPath(resolved)],
    entry: entry,
    allowPreference: true,
  );
  if (byNameResult.song != null) {
    return _matched(entry, byNameResult.song!, M3uMatchTier.name);
  }
  noteCandidates(byNameResult.candidates);

  final label = entry.label;
  if (label == null) {
    return _unmatched(miss, candidates);
  }

  final artistTag = entry.artist;
  if (artistTag != null) {
    final artist = normalizeMatchText(artistTag);
    final title = normalizeMatchText(_stripArtistPrefix(label, artistTag));
    final hit = _select(
      byArtistTitle['$artist|$title'],
      entry: entry,
      allowPreference: true,
    );
    if (hit.song != null) {
      return _matched(entry, hit.song!, M3uMatchTier.metadata);
    }
  }

  final byFullLabel = _select(
    byLabel[normalizeMatchText(label)],
    entry: entry,
    allowPreference: true,
  );
  if (byFullLabel.song != null) {
    return _matched(entry, byFullLabel.song!, M3uMatchTier.metadata);
  }

  // 标签只有标题（或本机歌手标签与来源不同）时退回按标题匹配。
  // 证据弱，因此要求候选唯一，不做偏好挑选。
  final byTitleResult = _select(
    byTitle[normalizeMatchText(_titleCandidate(label))],
    entry: entry,
    allowPreference: false,
  );
  if (byTitleResult.song != null) {
    return _matched(entry, byTitleResult.song!, M3uMatchTier.metadata);
  }
  noteCandidates(byTitleResult.candidates);

  return _unmatched(miss, candidates);
}

/// 命中：把歌曲包成 [_Outcome]，未命中原因用不到。
_Outcome _matched(M3uEntry entry, Song song, M3uMatchTier tier) => (
  match: M3uMatch(entry: entry, song: song, tier: tier),
  miss: M3uMissReason.notFound,
  candidates: 0,
);

/// 未命中：命中信息为空，带上原因与候选数供报告/日志使用。
_Outcome _unmatched(M3uMissReason miss, int candidates) =>
    (match: null, miss: miss, candidates: candidates);

/// 单条条目的匹配结果：命中则 [match] 非空，未命中则带 [miss] 原因。
typedef _Outcome = ({M3uMatch? match, M3uMissReason miss, int candidates});

/// 某一级匹配的结果：命中歌曲（可能为空）与该级剩余的候选数。
///
/// 候选数供未命中时区分「库中没有」与「有多个候选但不敢猜」。
typedef _Selected = ({Song? song, int candidates});

/// 在候选里挑一首：先用时长/专辑收窄，唯一则命中。
///
/// [allowPreference] 为真时，收窄后仍是多个候选就按确定性规则挑一个
/// （同一首歌的多份拷贝：flac / m4a 各一份）；为假时视为歧义、返回空歌曲。
_Selected _select(
  List<Song>? candidates, {
  required M3uEntry entry,
  required bool allowPreference,
}) {
  if (candidates == null || candidates.isEmpty) {
    return (song: null, candidates: 0);
  }

  var pool = candidates;
  if (pool.length > 1 && entry.durationSeconds > 0) {
    pool = _narrowByDuration(pool, entry.durationSeconds);
  }
  if (pool.length > 1) {
    pool = _narrowByAlbum(pool, entry.album);
  }
  if (pool.length == 1) return (song: pool.single, candidates: 1);
  if (!allowPreference) return (song: null, candidates: pool.length);
  return (song: _preferred(pool), candidates: pool.length);
}

List<Song> _narrowByDuration(List<Song> pool, int seconds) {
  for (final tolerance in const [1, 3]) {
    final narrowed = [
      for (final song in pool)
        if (song.durationMs != null &&
            ((song.durationMs! ~/ 1000) - seconds).abs() <= tolerance)
          song,
    ];
    if (narrowed.isNotEmpty) return narrowed;
  }
  return pool;
}

List<Song> _narrowByAlbum(List<Song> pool, String? album) {
  final key = normalizeMatchText(album);
  if (key.isEmpty) return pool;
  final narrowed = [
    for (final song in pool)
      if (normalizeMatchText(song.album) == key) song,
  ];
  return narrowed.isEmpty ? pool : narrowed;
}

const _losslessExtensions = {'flac', 'alac', 'wav', 'aiff', 'aif', 'ape', 'wv'};

bool _isLossless(Song song) => _losslessExtensions.contains(
  p.extension(song.filePath).toLowerCase().replaceFirst('.', ''),
);

/// 同一首歌有多份拷贝时的确定性取舍：无损优先，其次 id 最小。
Song _preferred(List<Song> pool) {
  final sorted = [...pool]
    ..sort((a, b) {
      final aLossless = _isLossless(a);
      final bLossless = _isLossless(b);
      if (aLossless != bLossless) return bLossless ? 1 : -1;
      return a.id.compareTo(b.id);
    });
  return sorted.first;
}

String _pathKey(String path, {required bool caseInsensitive}) {
  final normalized = p.normalize(path);
  return caseInsensitive ? normalized.toLowerCase() : normalized;
}

String _nameKeyOfPath(String path) {
  final albumDir = p.basename(p.dirname(path));
  final stem = p.basenameWithoutExtension(path);
  return '${normalizeMatchText(albumDir)}/${normalizeMatchText(stem)}';
}

String _labelOf(Song song) {
  final artist = (song.artist ?? '').trim();
  return artist.isEmpty ? song.title : '$artist - ${song.title}';
}

/// 从 `Artist - Title` 里剥掉歌手前缀（歌手匹配时），否则原样返回。
String _stripArtistPrefix(String label, String artist) {
  final separator = label.indexOf(' - ');
  if (separator < 0) return label;
  final head = label.substring(0, separator);
  if (normalizeMatchText(head) != normalizeMatchText(artist)) return label;
  return label.substring(separator + 3);
}

/// 标签里可当作标题的部分：`Artist - Title` 取分隔符之后，否则整串。
String _titleCandidate(String label) {
  final separator = label.indexOf(' - ');
  return separator < 0 ? label : label.substring(separator + 3);
}

void _add(Map<String, List<Song>> index, String key, Song song) {
  if (key.isEmpty) return;
  (index[key] ??= <Song>[]).add(song);
}
