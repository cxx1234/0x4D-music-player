import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/utils/scroll_title.dart';

void main() {
  group('shouldShowTopBarTitle', () {
    test('大标题未完全滚出时保持隐藏', () {
      expect(
        shouldShowTopBarTitle(
          offset: 40,
          headerExtent: 56,
          currentlyShown: false,
        ),
        isFalse,
      );
    });

    test('滚过大标题高度后显示', () {
      expect(
        shouldShowTopBarTitle(
          offset: 56,
          headerExtent: 56,
          currentlyShown: false,
        ),
        isTrue,
      );
    });

    test('已显示时滚回接近大标题才撤掉（回差 8）', () {
      expect(
        shouldShowTopBarTitle(
          offset: 52,
          headerExtent: 56,
          currentlyShown: true,
        ),
        isTrue,
      );
      expect(
        shouldShowTopBarTitle(
          offset: 48,
          headerExtent: 56,
          currentlyShown: true,
        ),
        isFalse,
      );
    });

    test('还没量到大标题高度时保持现状', () {
      expect(
        shouldShowTopBarTitle(
          offset: 120,
          headerExtent: 0,
          currentlyShown: false,
        ),
        isFalse,
      );
      expect(
        shouldShowTopBarTitle(offset: 0, headerExtent: 0, currentlyShown: true),
        isTrue,
      );
    });

    test('名字换成两行（阈值变大）时判定跟着走', () {
      expect(
        shouldShowTopBarTitle(
          offset: 70,
          headerExtent: 88,
          currentlyShown: false,
        ),
        isFalse,
      );
      expect(
        shouldShowTopBarTitle(
          offset: 88,
          headerExtent: 88,
          currentlyShown: false,
        ),
        isTrue,
      );
    });

    test('revealRatio 0.5：名字滚出一半就显示，回差也按同一阈值算', () {
      expect(
        shouldShowTopBarTitle(
          offset: 43,
          headerExtent: 88,
          currentlyShown: false,
          revealRatio: 0.5,
        ),
        isFalse,
      );
      expect(
        shouldShowTopBarTitle(
          offset: 44,
          headerExtent: 88,
          currentlyShown: false,
          revealRatio: 0.5,
        ),
        isTrue,
      );
      expect(
        shouldShowTopBarTitle(
          offset: 40,
          headerExtent: 88,
          currentlyShown: true,
          revealRatio: 0.5,
        ),
        isTrue,
      );
      expect(
        shouldShowTopBarTitle(
          offset: 36,
          headerExtent: 88,
          currentlyShown: true,
          revealRatio: 0.5,
        ),
        isFalse,
      );
    });
  });
}
