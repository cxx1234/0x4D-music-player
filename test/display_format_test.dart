import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/utils/display_format.dart';

void main() {
  group('formatFileSize', () {
    test('按 B / KB / MB / GB 分档', () {
      expect(formatFileSize(0), '0 B');
      expect(formatFileSize(1023), '1023 B');
      expect(formatFileSize(1024), '1 KB');
      expect(formatFileSize(1536), '2 KB');
      expect(formatFileSize(10 * 1024 * 1024 + 512 * 1024), '10.5 MB');
      expect(formatFileSize(1536 * 1024 * 1024), '1.50 GB');
    });
  });

  group('formatDurationMs', () {
    test('分:秒，秒不足两位补零', () {
      expect(formatDurationMs(0), '0:00');
      expect(formatDurationMs(268000), '4:28');
      expect(formatDurationMs(3599000), '59:59');
    });

    test('秒数四舍五入会进位（59.6s → 1:00 而不是 0:60）', () {
      expect(formatDurationMs(59600), '1:00');
    });

    test('超过一小时带小时段', () {
      expect(formatDurationMs(3600000), '1:00:00');
      expect(formatDurationMs(3661000), '1:01:01');
    });

    test('空值或负数返回 null', () {
      expect(formatDurationMs(null), isNull);
      expect(formatDurationMs(-1), isNull);
    });
  });

  group('formatBitrate', () {
    test('一律 kbps，超过 1 Mbps 也不换单位', () {
      expect(formatBitrate(320000), '320 kbps');
      expect(formatBitrate(1000000), '1000 kbps');
      expect(formatBitrate(1044077), '1044 kbps');
      expect(formatBitrate(3196995), '3197 kbps');
    });

    test('取整到 1 kbps', () {
      expect(formatBitrate(1000), '1 kbps');
      expect(formatBitrate(1499), '1 kbps');
      expect(formatBitrate(1500), '2 kbps');
    });

    test('空值或非正数返回 null', () {
      expect(formatBitrate(null), isNull);
      expect(formatBitrate(0), isNull);
    });
  });

  group('formatSampleRate', () {
    test('整数 kHz 不带小数，非整数保留一位', () {
      expect(formatSampleRate(8000), '8 kHz');
      expect(formatSampleRate(48000), '48 kHz');
      expect(formatSampleRate(96000), '96 kHz');
      expect(formatSampleRate(44100), '44.1 kHz');
      expect(formatSampleRate(88200), '88.2 kHz');
    });

    test('空值或非正数返回 null', () {
      expect(formatSampleRate(null), isNull);
      expect(formatSampleRate(0), isNull);
    });
  });

  group('formatBitDepth', () {
    test('位深带 bit 单位', () {
      expect(formatBitDepth(16), '16 bit');
      expect(formatBitDepth(24), '24 bit');
    });

    test('空值或非正数返回 null（有损格式没有位深）', () {
      expect(formatBitDepth(null), isNull);
      expect(formatBitDepth(0), isNull);
    });
  });

  group('formatFileType', () {
    test('编码与扩展名不同时才拼接（MP4 家族 / 改名文件 / 压缩 WAV）', () {
      expect(formatFileType('M4A', 'ALAC'), 'M4A (ALAC)');
      expect(formatFileType('M4A', 'AAC-LC'), 'M4A (AAC-LC)');
      expect(formatFileType('MP3', 'FLAC'), 'MP3 (FLAC)');
      expect(formatFileType('WAV', 'PCM'), 'WAV (PCM)');
      expect(formatFileType('OGG', 'Opus'), 'OGG (Opus)');
    });

    test('扩展名本身就是编码时不重复', () {
      expect(formatFileType('MP3', 'MP3'), 'MP3');
      expect(formatFileType('FLAC', 'FLAC'), 'FLAC');
      expect(formatFileType('MP3', 'mp3'), 'MP3');
      expect(formatFileType('FLAC', ' FLAC '), 'FLAC');
    });

    test('容器没识别出编码时只显示容器，空白也照旧', () {
      expect(formatFileType('M4A', null), 'M4A');
      expect(formatFileType('M4A', ''), 'M4A');
      expect(formatFileType('M4A', '   '), 'M4A');
    });

    test('无扩展名时只显示编码，两者都缺返回 null', () {
      expect(formatFileType('', 'ALAC'), 'ALAC');
      expect(formatFileType('', null), isNull);
      expect(formatFileType('', ''), isNull);
    });
  });

  group('averageBitrateBps', () {
    test('用文件大小 ÷ 时长，忽略解析器给的位率', () {
      // 真实样本：16-bit / 44.1 kHz FLAC。文件级平均码率 ≈ 1044077，
      // 与解析器的音频流码率（约 1.03 Mbps）不是同一个口径。
      final value = averageBitrateBps(
        fileSize: 36544379,
        durationMs: 280013,
        fallbackBps: 705600,
      );
      expect(value, 1044077);
    });

    test('算不出平均码率时才回退解析值', () {
      expect(
        averageBitrateBps(fileSize: 1000, durationMs: 0, fallbackBps: 320000),
        320000,
      );
      expect(
        averageBitrateBps(
          fileSize: null,
          durationMs: 1000,
          fallbackBps: 320000,
        ),
        320000,
      );
      expect(averageBitrateBps(fileSize: 1000, durationMs: 1000), 8000);
      expect(averageBitrateBps(fallbackBps: 0), isNull);
      expect(averageBitrateBps(), isNull);
    });
  });
}
