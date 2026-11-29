import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/database/database.dart';

void main() {
  // 迁移用例要在同一 isolate 里先后开两个 AppDatabase（关掉再重开），
  // 不与别的测试共享 QueryExecutor，drift 的重复实例告警在这里是误报。
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<Set<String>> indexNames(String table) async {
    final rows = await db.customSelect('PRAGMA index_list("$table")').get();
    return rows.map((r) => r.data['name'] as String).toSet();
  }

  test('新建库自动创建全部查询索引', () async {
    expect(
      await indexNames('songs'),
      containsAll([
        'idx_songs_avail_sort',
        'idx_songs_album_id',
        'idx_songs_artist_id',
        'idx_songs_fav_avail',
      ]),
    );
    expect(
      await indexNames('playlist_songs'),
      containsAll(['idx_plsongs_playlist', 'idx_plsongs_song']),
    );
    expect(await indexNames('albums'), contains('idx_albums_artist'));
  });

  test('索引幂等：重复建不报错（IF NOT EXISTS）', () async {
    // 直接再执行一次建索引语句应静默成功（迁移重试/重复升级安全）。
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_songs_avail_sort '
      'ON songs(is_available, title_sort_key)',
    );
    expect(await indexNames('songs'), contains('idx_songs_avail_sort'));
  });

  test('v6 库升级到 v7 补上 songs.bit_depth / songs.codec 列', () async {
    final dir = Directory.systemTemp.createTempSync('db_migration_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/library.sqlite');

    // 建到当前 schema，再退回 v6 的形状：没有 bit_depth、user_version = 6。
    final fresh = AppDatabase(NativeDatabase(file));
    await fresh.customSelect('SELECT 1').get();
    await fresh.customStatement('ALTER TABLE songs DROP COLUMN bit_depth');
    await fresh.customStatement('ALTER TABLE songs DROP COLUMN codec');
    await fresh.customStatement('PRAGMA user_version = 6');
    await fresh.close();

    final upgraded = AppDatabase(NativeDatabase(file));
    addTearDown(() => upgraded.close());

    final columns = await upgraded
        .customSelect('PRAGMA table_info(songs)')
        .get()
        .then((rows) => rows.map((r) => r.data['name'] as String).toSet());
    expect(columns, containsAll(<String>['bit_depth', 'codec']));
  });
}
