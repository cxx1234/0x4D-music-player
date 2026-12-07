import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/services/playback_feedback_service.dart';
import '../core/services/player_service.dart';
import '../core/services/service_locator.dart';
import '../core/services/sleep_timer_service.dart';
import 'player_controls.dart';
import 'player_progress_bar.dart';
import 'sleep_timer_button.dart';

/// 全宽底部播放条：进度条 + 控制按钮 + 音量滑块（最右），不含播放信息。
///
/// 宽窄窗口共用；[compact] 传 true 时控制按钮用小号（窄窗口）。
class PlayerBar extends StatelessWidget {
  final PlayerService player;
  final ThemeData theme;
  final ValueChanged<Duration> onSeek;
  final bool compact;

  /// 外部操作（快捷键/媒体键）的脉冲源，透传给 [PlayerControls]。
  final ValueListenable<PlaybackPulse?>? pulses;

  /// 睡眠定时服务；null 时从 `ServiceLocator` 取（未初始化则左侧槽位留空）。
  final SleepTimerService? sleepTimer;

  /// 队列为空时播放键的兜底动作（播放页：从音乐库随机开始）。
  final VoidCallback? onEmptyPlay;

  const PlayerBar({
    super.key,
    required this.player,
    required this.theme,
    required this.onSeek,
    this.compact = false,
    this.pulses,
    this.sleepTimer,
    this.onEmptyPlay,
  });

  @override
  Widget build(BuildContext context) {
    // 睡眠定时入口：优先用注入的实例（测试），否则取全局服务；两者都没有
    // （未初始化的 widget 测试）时左侧槽位留空。
    final timer =
        sleepTimer ??
        (ServiceLocator.isReady ? ServiceLocator.sleepTimer : null);
    final hasSong = player.currentSong != null;
    return Material(
      // 与主界面底部栏一致：surfaceContainerLow 与页面背景区分。
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── 进度条（全宽）──
            // 进度需随 positionStream（~200ms）刷新：这里局部订阅本 service，
            // 只让进度条子树随进度重建，避免父级整页连带重建。
            ListenableBuilder(
              listenable: player,
              builder: (context, _) => PlayerProgressBar(
                position: player.position,
                duration: player.duration,
                onSeek: hasSong ? onSeek : _ignoreSeek,
                enabled: hasSong,
                theme: theme,
              ),
            ),
            const SizedBox(height: 4),
            // ── 控制按钮（整条正中心）+ 音量滑块（最右）──
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 左侧与音量块等宽的槽位，让控制按钮严格居中于整条
                // （不被右侧音量区挤偏）；睡眠定时入口就放在这里。
                SizedBox(
                  width: _kVolumeBlockWidth,
                  child: timer == null
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: SleepTimerButton(
                            timer: timer,
                            theme: theme,
                            compact: compact,
                          ),
                        ),
                ),
                Expanded(
                  child: PlayerControls(
                    player: player,
                    theme: theme,
                    compact: compact,
                    pulses: pulses,
                    onEmptyPlay: onEmptyPlay,
                  ),
                ),
                SizedBox(
                  width: _kVolumeBlockWidth,
                  child: _VolumeSlider(player: player, theme: theme),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 音量块总宽（图标 20 + 间距 4 + 滑块 120）。左右各占一块使控制按钮居中。
const double _kVolumeBlockWidth = 144;

/// 空队列时进度条的占位回调（滑块已禁用，不会真正触发）。
void _ignoreSeek(Duration _) {}

/// 音量滑块：显示当前音量并拖动调整（0.0~1.0，持久化到 settings）。
///
/// 拖动时在滑块上方显示百分比提示（字号与进度条时长一致）。
class _VolumeSlider extends StatefulWidget {
  final PlayerService player;
  final ThemeData theme;

  const _VolumeSlider({required this.player, required this.theme});

  @override
  State<_VolumeSlider> createState() => _VolumeSliderState();
}

class _VolumeSliderState extends State<_VolumeSlider> {
  PlayerService get player => widget.player;
  ThemeData get theme => widget.theme;

  /// 外部调音（菜单 ⌘↑/⌘↓ 等）后百分比提示的保留时长。
  static const Duration _kHintDuration = Duration(milliseconds: 1200);

  /// 拖动中的音量值（null = 未拖动，隐藏百分比提示）。
  double? _dragValue;

  /// 外部调音后短暂展示的音量值（null = 不展示提示）。
  double? _hintValue;
  Timer? _hintTimer;

  /// 最近一次引擎音量（用于检测外部音量变化，如 macOS 菜单 ⌘↑/⌘↓）。
  late double _lastVolume;

  @override
  void initState() {
    super.initState();
    _lastVolume = player.volume;
    // 监听引擎音量变化：菜单/其他入口调音量时滑块即时同步。
    // 仅音量值实际变化才重建，播放进度 notify 不会触发（值未变）。
    player.addListener(_onPlayerChanged);
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    player.removeListener(_onPlayerChanged);
    super.dispose();
  }

  void _onPlayerChanged() {
    final v = player.volume;
    if (v == _lastVolume) return;
    _lastVolume = v;
    if (!mounted) return;
    // 拖动中 UI 已由 onChanged 的 setState 驱动，无需重复重建。
    if (_dragValue != null) return;
    // 外部调音（菜单 ⌘↑/⌘↓）：滑块位置本就会同步，但百分比提示原先只在拖动时
    // 出现，快捷键调音看不到数值。这里补一个短时提示，并在连续按键时重新计时
    // （长按 ⌘↑ 自动重复期间提示不会闪烁）。
    setState(() => _hintValue = v);
    _hintTimer?.cancel();
    _hintTimer = Timer(_kHintDuration, () {
      if (!mounted) return;
      setState(() => _hintValue = null);
    });
  }

  IconData _iconFor(double v) {
    if (v <= 0) return Icons.volume_off_rounded;
    if (v < 0.5) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  @override
  Widget build(BuildContext context) {
    // 音量只在用户拖动/启动恢复时变化，不随播放进度刷新，
    // 无需订阅整个 service（否则播放中每 ~200ms 重建滑块）。
    final volume = _dragValue ?? player.volume;
    // 百分比提示：拖动中跟手，外部调音（快捷键）后短暂显示。
    final hintValue = _dragValue ?? _hintValue;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _iconFor(volume),
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            SliderTheme(
              data: SliderThemeData(
                // 与进度条一致：小圆点 + 细轨道。
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: SizedBox(
                width: 120,
                child: Slider(
                  value: volume,
                  onChangeStart: (v) => setState(() => _dragValue = v),
                  onChanged: (v) {
                    setState(() => _dragValue = v);
                    // 拖动中只实时应用到引擎，不写盘（避免每格重写 settings.json）。
                    player.setVolume(v);
                  },
                  onChangeEnd: (v) {
                    setState(() => _dragValue = null);
                    // 拖动结束才落盘一次。
                    ServiceLocator.settings.setVolume(v);
                  },
                ),
              ),
            ),
          ],
        ),
        if (hintValue != null)
          // 提示贴音量条上方（文本高 ~16 + 间距 ~3），水平居中。
          Positioned(
            top: -10,
            left: 0,
            right: -26,
            child: IgnorePointer(
              child: Center(
                child: Text(
                  '${(hintValue * 100).round()}%',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
