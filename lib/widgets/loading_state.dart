import 'dart:async';

import 'package:flutter/material.dart';

/// 统一的「正在加载」占位。
///
/// 全 App 的加载态只走这一个组件（歌词面板除外 —— 它的尺寸由歌词区布局决定）：
/// 24×24、`strokeWidth 2`、`onSurfaceVariant @ 0.6`，与歌词面板的细环同一套观感。
///
/// **延迟 [delay] 才淡入**：本地 DB 查询通常几十毫秒，直接显示会让每次切页都闪一下。
class LoadingState extends StatefulWidget {
  const LoadingState({super.key, this.label, this.fill = true});

  /// 可选说明文案（如「正在载入歌单」）。
  final String? label;

  /// true = 撑满可用空间并居中；false = 只占自身尺寸（嵌进行内时用）。
  final bool fill;

  /// 出现前的静默期：比它短的加载什么都不显示。
  static const Duration delay = Duration(milliseconds: 120);

  @override
  State<LoadingState> createState() => _LoadingStateState();
}

class _LoadingStateState extends State<LoadingState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(LoadingState.delay, () {
      if (mounted) _fade.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = FadeTransition(
      opacity: _fade,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
          if (widget.label != null) ...[
            const SizedBox(height: 12),
            Text(
              widget.label!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
    return widget.fill ? Center(child: content) : content;
  }
}
