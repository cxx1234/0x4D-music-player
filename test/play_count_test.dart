import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/core/database/database.dart';
import 'package:txvziwm/core/services/play_queue.dart';
import 'package:txvziwm/core/services/player_service.dart';

import 'helpers/fake_audio_engine.dart';

/// 播放次数（「常听」排序的数据来源）的计数语义测试。
///
/// 契约：进度达到 `min(时长/2, 30s)` 才算「听过一遍」，且**一遍播放只计一次**；
/// 暂停态、加载窗口、失败跳过都不计数。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioEngine engine;
  late PlayerService player;
  late List<int> recorded;

  setUp(() {
    engine = FakeAudioEngine();
    recorded = <int>[];
    player = PlayerService(
      engine,
      playQueue: PlayQueue(),
      random: Random(1),
      recordPlay: (songId) async => recorded.add(songId),
    );
  });

  tearDown(() => player.dispose());

  /// 推进引擎进度并等待事件送达（broadcast 流是异步投递）。
  Future<void> tick(Duration position) async {
    engine.setPosition(position);
    await pumpEventQueue();
  }

  test('进度未达阈值 → 不计次', () async {
    await player.playFromList([_song(1)]);
    // 引擎固定 3 分钟 → 阈值 = min(180s/2, 30s) = 30s。
    await tick(const Duration(seconds: 20));
    expect(recorded, isEmpty);
  });

  test('进度达到阈值 → 计一次', () async {
    await player.playFromList([_song(1)]);
    await tick(const Duration(seconds: 30));
    expect(recorded, [1]);
  });

  test('跨过阈值后继续推进 → 同一遍不重复计次', () async {
    await player.playFromList([_song(1)]);
    await tick(const Duration(seconds: 31));
    await tick(const Duration(seconds: 60));
    await tick(const Duration(seconds: 120));
    expect(recorded, [1]);
  });

  test('暂停态 seek 越过阈值 → 不计次；恢复播放后才计', () async {
    await player.playFromList([_song(1)]);
    await player.pause();
    await player.seek(const Duration(seconds: 60));
    await pumpEventQueue();
    expect(recorded, isEmpty, reason: '暂停不推进，不该算听过');

    await player.play();
    await tick(const Duration(seconds: 61));
    expect(recorded, [1]);
  });

  test('切换曲目后各自独立计次', () async {
    await player.playFromList([_song(1), _song(2)]);
    await tick(const Duration(seconds: 31));
    await player.next();
    await tick(const Duration(seconds: 31));
    expect(recorded, [1, 2]);
  });

  test('单曲循环重播 → 每一遍各计一次', () async {
    player.toggleSingleRepeat();
    await player.playFromList([_song(1)]);
    await tick(const Duration(seconds: 31));
    expect(recorded, [1]);

    engine.complete(); // 播完 → 单曲循环回首重播
    await pumpEventQueue();
    await tick(const Duration(seconds: 31));
    expect(recorded, [1, 1], reason: '重播是新的一遍播放');
  });

  test('短曲按「时长一半」判定（低于 30 秒上限）', () async {
    final shortEngine = FakeAudioEngine(duration: const Duration(seconds: 40));
    final shortPlayer = PlayerService(
      shortEngine,
      playQueue: PlayQueue(),
      random: Random(1),
      recordPlay: (songId) async => recorded.add(songId),
    );
    addTearDown(shortPlayer.dispose);

    await shortPlayer.playFromList([_song(1)]);
    shortEngine.setPosition(const Duration(seconds: 19));
    await pumpEventQueue();
    expect(recorded, isEmpty);

    shortEngine.setPosition(const Duration(seconds: 20));
    await pumpEventQueue();
    expect(recorded, [1]);
  });
}

Song _song(int id) => Song(
  id: id,
  title: 'Song $id',
  filePath: '/music/$id.mp3',
  fileName: 'Song $id.mp3',
  hasEmbeddedArt: 0,
  hasEmbeddedLyrics: 0,
  dateAdded: DateTime(2026, 1, 1),
  playCount: 0,
  isFavorite: 0,
  isAvailable: 1,
  durationMs: 180000,
);
