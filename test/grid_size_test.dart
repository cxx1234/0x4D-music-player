import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/constants/grid_size.dart';
import 'package:txvziwm/widgets/cached_album_art.dart';

/// 网格尺寸档位与封面解码尺寸提示的契约。
void main() {
  test('档位从「小」到「超大」：格宽递增、列数上限递减', () {
    final sizes = GridSize.values;
    for (var i = 1; i < sizes.length; i++) {
      expect(
        sizes[i].maxCrossAxisExtent,
        greaterThan(sizes[i - 1].maxCrossAxisExtent),
        reason: '${sizes[i].name} 应该比 ${sizes[i - 1].name} 的格子更宽',
      );
      expect(
        sizes[i].maxCrossAxisCount,
        lessThanOrEqualTo(sizes[i - 1].maxCrossAxisCount),
        reason: '${sizes[i].name} 的列数上限不应高于 ${sizes[i - 1].name}',
      );
    }
  });

  test('默认档是 medium（= 2026-12 之前写死的 260 / 8）', () {
    expect(GridSize.fromName(null), GridSize.medium);
    expect(GridSize.fromName('unknown'), GridSize.medium);
    expect(GridSize.fromName('medium'), GridSize.medium);
    expect(GridSize.medium.maxCrossAxisExtent, 260);
    expect(GridSize.medium.maxCrossAxisCount, 8);
  });

  test('档位名可往返（持久化用 name）', () {
    for (final size in GridSize.values) {
      expect(GridSize.fromName(size.name), size);
    }
  });

  test('网格传 decodeSizeHint 后按档位宽解码，不再是 256', () {
    // 大档 340 × 2x = 680，而不是 256 × 2 = 512。
    expect(albumArtDecodeWidth(double.infinity, 2.0, hint: 340), 680);
    // 不传 hint 仍回落 256。
    expect(albumArtDecodeWidth(double.infinity, 2.0), 512);
    // 有限尺寸优先于 hint（列表行封面不受影响）。
    expect(albumArtDecodeWidth(44, 2.0, hint: 340), 88);
  });
}
