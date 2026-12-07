import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/widgets/hover_play_avatar.dart';
import 'package:txvziwm/widgets/list_item_tile.dart';

import 'helpers/l10n.dart';

/// 行首首字头像的悬停「播放全部」。
///
/// 契约（与 `test/cover_card_test.dart` 同一套）：
/// - 桌面：未悬停时播放按钮不接点击，点头像仍是行点击（进详情）；
///   悬停或键盘聚焦到行后显形可点。
/// - 触屏、或没有可播歌曲：不构建播放态。

Widget _harness({
  VoidCallback? onTap,
  VoidCallback? onPlayAll,
  bool enabled = true,
}) {
  return localizedApp(
    home: Scaffold(
      body: ListView(
        itemExtent: 72,
        children: [
          ListItemTile(
            leading: HoverPlayAvatar(
              label: 'Adele',
              enabled: enabled,
              onPlayAll: onPlayAll ?? () {},
            ),
            title: 'Adele',
            subtitle: '10 首歌曲',
            onTap: onTap ?? () {},
          ),
        ],
      ),
    ),
  );
}

Future<TestGesture> _hoverAvatar(WidgetTester tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(tester.getCenter(find.byType(HoverPlayAvatar)));
  await tester.pump();
  return gesture;
}

Iterable<double> _revealOpacities(WidgetTester tester) => tester
    .widgetList<AnimatedOpacity>(
      find.descendant(
        of: find.byType(HoverPlayAvatar),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .map((w) => w.opacity);

void main() {
  group('桌面平台', () {
    testWidgets(
      '未悬停时点头像仍是行点击，不触发播放',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        var taps = 0;
        var plays = 0;
        await tester.pumpWidget(
          _harness(onTap: () => taps++, onPlayAll: () => plays++),
        );

        expect(_revealOpacities(tester), everyElement(0));

        await tester.tapAt(tester.getCenter(find.byType(HoverPlayAvatar)));
        await tester.pump();
        expect(taps, 1, reason: '隐藏态的播放按钮不能吃掉头像的点击');
        expect(plays, 0);
      },
    );

    testWidgets(
      '悬停后播放按钮显形，点了播放且不进详情',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        var taps = 0;
        var plays = 0;
        await tester.pumpWidget(
          _harness(onTap: () => taps++, onPlayAll: () => plays++),
        );

        final gesture = await _hoverAvatar(tester);
        await tester.pumpAndSettle();
        expect(_revealOpacities(tester), everyElement(1));

        await tester.tap(find.byIcon(Icons.play_arrow_rounded));
        await tester.pumpAndSettle();
        expect(plays, 1);
        expect(taps, 0);

        // 移出后恢复隐藏，点击重新落到行上。
        await gesture.moveTo(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(_revealOpacities(tester), everyElement(0));
      },
    );

    testWidgets(
      '键盘 Tab 进行后按钮显形，可继续 Tab 到播放键触发',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        var plays = 0;
        await tester.pumpWidget(_harness(onPlayAll: () => plays++));

        expect(_revealOpacities(tester), everyElement(0));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(
          _revealOpacities(tester),
          everyElement(1),
          reason: '行拿到焦点后应显形，否则键盘用户看不到播放入口',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(plays, 1);
      },
    );
  });

  group('触屏平台', () {
    testWidgets(
      '不构建播放按钮，点头像仍是行点击',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        var taps = 0;
        var plays = 0;
        await tester.pumpWidget(
          _harness(onTap: () => taps++, onPlayAll: () => plays++),
        );

        expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
        expect(_revealOpacities(tester), isEmpty);

        await tester.tap(find.byType(HoverPlayAvatar));
        await tester.pump();
        expect(taps, 1);
        expect(plays, 0);
      },
    );
  });

  testWidgets('没有可播歌曲时不构建播放按钮', variant: TargetPlatformVariant.desktop(), (
    tester,
  ) async {
    await tester.pumpWidget(_harness(enabled: false));

    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    expect(_revealOpacities(tester), isEmpty);
  });
}
