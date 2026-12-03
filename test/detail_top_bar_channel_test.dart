import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/widgets/detail_top_bar.dart';

import 'helpers/l10n.dart';

void main() {
  testWidgets('窗口通道调用失败时只记日志，不把异常抛给 zone', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const channel = MethodChannel('com.jerryc.txvziwm/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'unavailable'),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          appBar: DetailTopBar(
            title: 'Album',
            actions: const [SizedBox(width: 8)],
          ),
          body: const SizedBox(),
        ),
      ),
    );
    await tester.pump();

    // 销毁时还会再上报两次（关闭拦截 + 宽度归零），同样不能抛出。
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
