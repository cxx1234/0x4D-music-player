import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/l10n.dart';

/// 多碟专辑的碟标题：**两种语言都来自 ARB**，且「碟」与编号之间留 EN SPACE。
///
/// 这里守的是 2026-12-13 之前的那个洞 —— 标题曾写死成 `'DISC $disc'`，中文界面里
/// 也显示英文；而中文护栏（`no_hardcoded_strings_test`）只查中文字面量，抓不到
/// 英文。en 保留全大写（设计上就是「大写 + 宽字距」），zh 用「光盘 + 编号」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // U+2002 = EN SPACE（≈0.5em）。普通空格在 14pt 上只有约 4px，编号会贴在「光盘」
  // 后面；宽字距标题用 EN SPACE 才是"标签 + 值"的呼吸。「DISC 1」原本也是同样挤，
  // 一并加宽。
  test('中文：光盘 + 编号', () async {
    final l10n = await loadL10n(const Locale('zh'));
    expect(l10n.albumDiscLabel(1), '光盘\u20021');
    expect(l10n.albumDiscLabel(2), '光盘\u20022');
  });

  test('英文：DISC + 编号（保留全大写）', () async {
    final l10n = await loadL10n(const Locale('en'));
    expect(l10n.albumDiscLabel(1), 'DISC\u20021');
    expect(l10n.albumDiscLabel(2), 'DISC\u20022');
  });
}
