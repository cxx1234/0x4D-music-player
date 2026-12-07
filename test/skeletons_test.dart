import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/constants/layout.dart';
import 'package:txvziwm/core/constants/list_density.dart';
import 'package:txvziwm/core/utils/grid_layout.dart';
import 'package:txvziwm/widgets/cover_card.dart';
import 'package:txvziwm/widgets/skeletons.dart';

/// 骨架必须和真实内容用同一套几何参数，否则加载完成时会跳一下。
void main() {
  testWidgets('网格骨架复用真实网格的档位参数与间距', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GridSkeleton(cellCount: 6))),
    );

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate = grid.gridDelegate as SliverGridDelegateWithClampedExtent;

    // 初始化未完成时 GridSizeBuilder 回落中档（260 / 8）。
    expect(delegate.maxCrossAxisExtent, 260);
    expect(delegate.maxCrossAxisCount, 8);
    expect(delegate.mainAxisSpacing, 24);
    expect(delegate.crossAxisSpacing, 24);
    expect(delegate.mainAxisExtentExtra, CoverCard.kCaptionHeight);
    // 顶部与左右同为 kContentInset：网格卡片没有行内留白，8 会显得上沿过窄。
    expect(
      grid.padding,
      const EdgeInsets.fromLTRB(
        kContentInset,
        kContentInset,
        kContentInset,
        16,
      ),
    );
  });

  testWidgets('列表骨架不可滚动（只是占位）', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SongListSkeleton(rowCount: 20))),
    );

    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.physics, isA<NeverScrollableScrollPhysics>());
    // 初始化前回落「舒适」档：骨架行高必须等于真实列表的默认行高，否则会跳。
    expect(list.itemExtent, ListDensity.comfortable.rowHeight);
  });
}
