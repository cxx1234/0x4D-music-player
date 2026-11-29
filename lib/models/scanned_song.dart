import 'dart:typed_data';

/// Represents a scanned audio file with its metadata.
class ScannedSong {
  final String filePath;
  final String fileName;
  final int fileSize;

  /// 文件最后修改时间(epoch ms),用于扫描变化检测。
  final int? lastModifiedMs;
  final String title;
  final String? artist;

  /// 专辑艺术家（独立标签，合集专辑区分于歌曲歌手）。
  final String? albumArtist;
  final String? album;
  final int? trackNumber;
  final int? discNumber;
  final int? durationMs;
  final int? year;
  final String? genre;
  final int? bitrate;
  final int? sampleRate;

  /// 解码后的位深（16 / 24 …），仅无损格式有值。
  final int? bitDepth;

  /// 解析器给出的编码名（`ALAC` / `AAC-LC` / `PCM` …）；容器无法识别时为 null。
  final String? codec;
  final String mimeType;

  /// Raw embedded album art bytes, if any.
  ///
  /// The caller (e.g. [SongRepository]) is responsible for caching this
  /// to disk with an album-keyed hash to avoid duplicates.
  final Uint8List? pictureBytes;

  /// MIME type of [pictureBytes], e.g. `"image/jpeg"`, `"image/png"`.
  final String? pictureMimeType;

  /// Whether the source audio file contains embedded album art.
  final bool hasEmbeddedArt;

  /// Whether the source audio file carries embedded lyrics
  /// (e.g. ID3 USLT / Vorbis LYRICS / MP4 ©lyr). 仅标志，歌词文本不入库。
  final bool hasEmbeddedLyrics;

  /// Path to an external `.lrc` lyrics file found alongside the audio file.
  final String? lyricsFilePath;

  const ScannedSong({
    required this.filePath,
    required this.fileName,
    required this.fileSize,
    this.lastModifiedMs,
    required this.title,
    this.artist,
    this.albumArtist,
    this.album,
    this.trackNumber,
    this.discNumber,
    this.durationMs,
    this.year,
    this.genre,
    this.bitrate,
    this.sampleRate,
    this.bitDepth,
    this.codec,
    required this.mimeType,
    this.pictureBytes,
    this.pictureMimeType,
    this.hasEmbeddedArt = false,
    this.hasEmbeddedLyrics = false,
    this.lyricsFilePath,
  });
}
