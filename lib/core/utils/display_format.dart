/// 纯展示格式化：扩展名 / 文件大小 / 时长 / 码率 / 采样率。
///
/// 只做字符串拼装，不含本地化文案 —— 单位（B、KB、kbps、kHz）按行业习惯保留
/// 拉丁字母，与信息卡既有的 `96000 Hz` 一致。日期不在这里处理：需要本地化
/// 格式，用 `MaterialLocalizations`。
library;

/// 从文件名取扩展名的大写形式（`song.flac` → `FLAC`）；无扩展名返回空串。
String fileTypeLabel(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) return '';
  return fileName.substring(dot + 1).toUpperCase();
}

/// 字节数 → 人类可读（B/KB/MB/GB）。
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// 时长（毫秒）→ `m:ss` / `h:mm:ss`；空值或负数返回 null（调用方隐藏整行）。
String? formatDurationMs(int? milliseconds) {
  if (milliseconds == null || milliseconds < 0) return null;
  final totalSeconds = (milliseconds / 1000).round();
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final twoDigitSeconds = seconds.toString().padLeft(2, '0');
  if (hours == 0) return '$minutes:$twoDigitSeconds';
  final twoDigitMinutes = minutes.toString().padLeft(2, '0');
  return '$hours:$twoDigitMinutes:$twoDigitSeconds';
}

/// 码率（bit/s）→ `320 kbps` / `1044 kbps`；空值或非正数返回 null。
///
/// 一律按 kbps 显示（不切 Mbps）：同一列里单位统一，无损文件才不会在
/// `1.04 Mbps` 与 `863 kbps` 之间跳档。取整到 1 kbps，足够区分码率档位。
String? formatBitrate(int? bitsPerSecond) {
  if (bitsPerSecond == null || bitsPerSecond <= 0) return null;
  return '${(bitsPerSecond / 1000).round()} kbps';
}

/// 采样率（Hz）→ `44.1 kHz` / `96 kHz`；空值或非正数返回 null。
String? formatSampleRate(int? hertz) {
  if (hertz == null || hertz <= 0) return null;
  final kilohertz = hertz / 1000;
  final text = kilohertz == kilohertz.roundToDouble()
      ? kilohertz.toStringAsFixed(0)
      : kilohertz.toStringAsFixed(1);
  return '$text kHz';
}

/// 位深 → `16 bit` / `24 bit`；空值或非正数返回 null。
String? formatBitDepth(int? bits) {
  if (bits == null || bits <= 0) return null;
  return '$bits bit';
}

/// 格式行的文本：容器 + 必要的编码，例如 `M4A (ALAC)`、`MP3 (FLAC)`。
///
/// 编码名由解析器给出（`ALAC` / `AAC-LC` / `FLAC` / `PCM` …，空串表示容器没
/// 识别出来）。只在与扩展名不同时拼接 —— `MP3`、`FLAC` 这类扩展名本身就是编码，
/// 拼上去只是 `MP3 (MP3)`；MP4 家族、改名文件、压缩 WAV 才需要补。
String? formatFileType(String fileType, String? codec) {
  final name = codec?.trim() ?? '';
  final distinct = name.isNotEmpty && name.toUpperCase() != fileType.toUpperCase()
      ? name
      : null;
  if (fileType.isEmpty) return distinct;
  return distinct == null ? fileType : '$fileType ($distinct)';
}

/// 文件平均码率（bit/s）：`文件大小 × 8 ÷ 时长`。
///
/// 解析器给的 `bitrate` **不能直接展示**：它是音频流口径（fork 对 FLAC / MP4
/// 已按真实音频帧计算），不含容器与封面开销；VBR MP3 更是只有某一帧的值 ——
/// 见 `docs/Pitfalls.md` C17。只有算不出平均码率时才回退解析值。
int? averageBitrateBps({int? fileSize, int? durationMs, int? fallbackBps}) {
  if (fileSize != null &&
      fileSize > 0 &&
      durationMs != null &&
      durationMs > 0) {
    return (fileSize * 8 * 1000 / durationMs).round();
  }
  return (fallbackBps != null && fallbackBps > 0) ? fallbackBps : null;
}
