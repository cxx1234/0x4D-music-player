import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/grid_size.dart';
import '../constants/list_density.dart';
import '../database/song_sort_order.dart';
import '../models/accent_color.dart';
import '../models/lyric_distance_blur_level.dart';
import '../models/lyric_effect_strength.dart';
import '../models/lyric_line_transition_style.dart';
import '../models/lyric_slide_alignment.dart';
import '../models/lyric_text_size.dart';
import '../utils/app_locale.dart';
import '../utils/logger.dart';

/// A music folder with an optional macOS security-scoped bookmark.
///
/// The [bookmark] field stores a base64-encoded `NSData` security-scoped
/// bookmark that allows the app to access this folder across restarts.
/// It is only used on macOS with App Sandbox enabled.
class MusicFolder {
  final String path;
  final String bookmark;

  const MusicFolder({required this.path, this.bookmark = ''});

  Map<String, dynamic> toJson() => {
    'path': path,
    if (bookmark.isNotEmpty) 'bookmark': bookmark,
  };

  factory MusicFolder.fromJson(Map<String, dynamic> json) {
    return MusicFolder(
      path: json['path'] as String,
      bookmark: json['bookmark'] as String? ?? '',
    );
  }
}

class AppSettings {
  final List<MusicFolder> musicFolders;
  final String themeMode;

  /// 界面语言（[kAppLocaleNames] 之一）：`'system'` / `'en'` / `'zh'`。
  final String locale;

  /// 界面强调色（[AccentColor.name]，如 'system'/'graphite'/'deepPurple'）。
  final String accentColor;

  /// 音乐库歌曲排序方式（[SongSortOrder.name]）。
  final String songSortOrder;

  /// 启动恢复队列后是否应用上次播放位置（续播）。
  final bool resumePlaybackPosition;

  /// 播放音量（0.0~1.0）。
  final double volume;

  /// 歌词字号档位（[LyricTextSize.name]）。
  final String lyricTextSize;

  /// 歌词是否显示翻译副行。
  final bool showTranslation;

  /// 歌词逐字填充（高亮遮罩）。
  final bool lyricWordHighlight;

  /// 歌词逐字跳动（Word Pop）。
  final bool lyricWordLift;

  /// 行间波浪（整行依次错位 + 起伏）。
  final bool lyricLineWave;

  /// 距离模糊档位（[LyricDistanceBlurLevel.name]）。
  final String lyricDistanceBlur;

  /// 是否显示前奏/间奏倒计时圆点。
  final bool lyricCountdown;

  /// 文本效果强度（[LyricEffectStrength.name]：standard / strong）。
  final String lyricEffectStrength;

  /// 切句动画风格（[LyricLineTransitionStyle.name]）。
  final String lyricLineTransition;

  /// 「滑入」的对齐方向（[LyricSlideAlignment.name]）。
  final String lyricSlideAlignment;

  /// 底栏是否显示「按播放进度填充」背景效果。
  final bool nowPlayingBarFill;

  /// 歌曲列表显示密度（[ListDensity.name]：comfortable / compact）。
  final String listDensity;

  /// 封面网格尺寸档位（[GridSize.name]：small / medium / large / extraLarge）。
  final String gridSize;

  /// 睡眠定时到点后是否先播完当前曲目再停止。
  ///
  /// `false`（默认）= 到点立即淡出暂停；`true` = 到点后转为"播完当前曲目再停"。
  final bool sleepTimerFinishCurrentTrack;

  /// 播放提示横幅（切歌 / 恢复播放）是否开启（默认开）。
  ///
  /// 只控制这两类桌面横幅；系统「正在播放」面板与媒体键（MediaControlService）
  /// 不受此开关影响。持久化键沿用旧的 `showTrackChangeNotification` 兼容读取
  /// （见 [AppSettings.fromJson]），改名只是为了让语义跟覆盖范围一致。
  final bool showPlaybackNotification;

  const AppSettings({
    this.musicFolders = const [],
    this.themeMode = 'system',
    this.locale = 'system',
    this.accentColor = 'graphite',
    this.songSortOrder = 'title',
    this.resumePlaybackPosition = true,
    this.volume = 1.0,
    this.lyricTextSize = 'medium',
    this.showTranslation = true,
    this.lyricWordHighlight = true,
    this.lyricWordLift = false,
    this.lyricLineWave = false,
    this.lyricDistanceBlur = 'off',
    this.lyricCountdown = true,
    this.lyricEffectStrength = 'standard',
    this.lyricLineTransition = 'classic',
    this.lyricSlideAlignment = 'left',
    this.nowPlayingBarFill = true,
    this.listDensity = 'comfortable',
    this.gridSize = 'medium',
    this.sleepTimerFinishCurrentTrack = false,
    this.showPlaybackNotification = true,
  });

  /// The raw folder paths (convenience getter).
  List<String> get folderPaths => musicFolders.map((f) => f.path).toList();

  Map<String, dynamic> toJson() => {
    'musicFolders': musicFolders.map((f) => f.toJson()).toList(),
    'themeMode': themeMode,
    'locale': locale,
    'accentColor': accentColor,
    'songSortOrder': songSortOrder,
    'resumePlaybackPosition': resumePlaybackPosition,
    'volume': volume,
    'lyricTextSize': lyricTextSize,
    'showTranslation': showTranslation,
    'lyricWordHighlight': lyricWordHighlight,
    'lyricWordLift': lyricWordLift,
    'lyricLineWave': lyricLineWave,
    'lyricDistanceBlur': lyricDistanceBlur,
    'lyricCountdown': lyricCountdown,
    'lyricEffectStrength': lyricEffectStrength,
    'lyricLineTransition': lyricLineTransition,
    'lyricSlideAlignment': lyricSlideAlignment,
    'nowPlayingBarFill': nowPlayingBarFill,
    'listDensity': listDensity,
    'gridSize': gridSize,
    'sleepTimerFinishCurrentTrack': sleepTimerFinishCurrentTrack,
    'showPlaybackNotification': showPlaybackNotification,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawFolders = json['musicFolders'];
    final List<MusicFolder> folders;

    if (rawFolders is List) {
      folders = rawFolders.map((e) {
        if (e is String) {
          // Legacy format: just a path string
          return MusicFolder(path: e);
        }
        return MusicFolder.fromJson(e as Map<String, dynamic>);
      }).toList();
    } else {
      folders = [];
    }

    return AppSettings(
      musicFolders: folders,
      themeMode: json['themeMode'] as String? ?? 'system',
      locale: normalizeAppLocaleName(json['locale'] as String?),
      accentColor: json['accentColor'] as String? ?? 'graphite',
      songSortOrder: json['songSortOrder'] as String? ?? 'title',
      resumePlaybackPosition: json['resumePlaybackPosition'] as bool? ?? true,
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      lyricTextSize: json['lyricTextSize'] as String? ?? 'medium',
      showTranslation: json['showTranslation'] as bool? ?? true,
      lyricWordHighlight: json['lyricWordHighlight'] as bool? ?? true,
      lyricWordLift: json['lyricWordLift'] as bool? ?? false,
      lyricLineWave: json['lyricLineWave'] as bool? ?? false,
      lyricDistanceBlur: json['lyricDistanceBlur'] as String? ?? 'off',
      lyricCountdown: json['lyricCountdown'] as bool? ?? true,
      lyricEffectStrength: json['lyricEffectStrength'] as String? ?? 'standard',
      lyricLineTransition: json['lyricLineTransition'] as String? ?? 'classic',
      lyricSlideAlignment: json['lyricSlideAlignment'] as String? ?? 'left',
      nowPlayingBarFill: json['nowPlayingBarFill'] as bool? ?? true,
      listDensity: json['listDensity'] as String? ?? 'comfortable',
      gridSize: json['gridSize'] as String? ?? 'medium',
      sleepTimerFinishCurrentTrack:
          json['sleepTimerFinishCurrentTrack'] as bool? ?? false,
      // 旧版本写出的是 showTrackChangeNotification：读它兜底，老配置无需迁移。
      showPlaybackNotification:
          json['showPlaybackNotification'] as bool? ??
          json['showTrackChangeNotification'] as bool? ??
          true,
    );
  }

  AppSettings copyWith({
    List<MusicFolder>? musicFolders,
    String? themeMode,
    String? locale,
    String? accentColor,
    String? songSortOrder,
    bool? resumePlaybackPosition,
    double? volume,
    String? lyricTextSize,
    bool? showTranslation,
    bool? lyricWordHighlight,
    bool? lyricWordLift,
    bool? lyricLineWave,
    String? lyricDistanceBlur,
    bool? lyricCountdown,
    String? lyricEffectStrength,
    String? lyricLineTransition,
    String? lyricSlideAlignment,
    bool? nowPlayingBarFill,
    String? listDensity,
    String? gridSize,
    bool? sleepTimerFinishCurrentTrack,
    bool? showPlaybackNotification,
  }) {
    return AppSettings(
      musicFolders: musicFolders ?? this.musicFolders,
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      accentColor: accentColor ?? this.accentColor,
      songSortOrder: songSortOrder ?? this.songSortOrder,
      resumePlaybackPosition:
          resumePlaybackPosition ?? this.resumePlaybackPosition,
      volume: volume ?? this.volume,
      lyricTextSize: lyricTextSize ?? this.lyricTextSize,
      showTranslation: showTranslation ?? this.showTranslation,
      lyricWordHighlight: lyricWordHighlight ?? this.lyricWordHighlight,
      lyricWordLift: lyricWordLift ?? this.lyricWordLift,
      lyricLineWave: lyricLineWave ?? this.lyricLineWave,
      lyricDistanceBlur: lyricDistanceBlur ?? this.lyricDistanceBlur,
      lyricCountdown: lyricCountdown ?? this.lyricCountdown,
      lyricEffectStrength: lyricEffectStrength ?? this.lyricEffectStrength,
      lyricLineTransition: lyricLineTransition ?? this.lyricLineTransition,
      lyricSlideAlignment: lyricSlideAlignment ?? this.lyricSlideAlignment,
      nowPlayingBarFill: nowPlayingBarFill ?? this.nowPlayingBarFill,
      listDensity: listDensity ?? this.listDensity,
      gridSize: gridSize ?? this.gridSize,
      sleepTimerFinishCurrentTrack:
          sleepTimerFinishCurrentTrack ?? this.sleepTimerFinishCurrentTrack,
      showPlaybackNotification:
          showPlaybackNotification ?? this.showPlaybackNotification,
    );
  }

  AppSettings addMusicFolder(MusicFolder folder) {
    if (musicFolders.any((f) => f.path == folder.path)) return this;
    return copyWith(musicFolders: [...musicFolders, folder]);
  }

  AppSettings removeMusicFolder(String path) {
    return copyWith(
      musicFolders: musicFolders.where((f) => f.path != path).toList(),
    );
  }
}

class SettingsService {
  AppSettings _settings = const AppSettings();
  late final String _filePath;
  bool _initialized = false;

  /// 写盘串行链：并发 setter（多个 `unawaited(setXxx())`）不会互相交错覆盖，
  /// 后写者按调用顺序落盘（与 PlayQueue 的写链同思路）。
  Future<void> _saveChain = Future.value();

  AppSettings get settings => _settings;
  bool get isInitialized => _initialized;

  /// Convenience getter for raw folder paths.
  List<String> get musicFolders => _settings.folderPaths;

  /// The full list of music folders including security-scoped bookmarks.
  List<MusicFolder> get musicFolderItems => _settings.musicFolders;

  /// 音乐库歌曲排序方式。
  SongSortOrder get songSortOrder =>
      SongSortOrder.fromName(_settings.songSortOrder);

  /// 持久化排序方式到 settings.json。
  Future<void> setSongSortOrder(SongSortOrder order) async {
    _settings = _settings.copyWith(songSortOrder: order.name);
    await _save();
  }

  /// 启动恢复队列后是否应用上次播放位置（续播）。供设置界面使用。
  bool get resumePlaybackPosition => _settings.resumePlaybackPosition;

  /// 持久化续播设置。
  Future<void> setResumePlaybackPosition(bool value) async {
    _settings = _settings.copyWith(resumePlaybackPosition: value);
    await _save();
  }

  /// 睡眠定时到点后是否先播完当前曲目再停止，供设置界面使用。
  bool get sleepTimerFinishCurrentTrack =>
      _settings.sleepTimerFinishCurrentTrack;

  /// 持久化睡眠定时到点行为。
  ///
  /// 播放中的定时读的是 `SleepTimerService.waitForTrackEnd` 回调，每次都取
  /// 最新值，因此改完立即生效（无需通知播放器）。
  Future<void> setSleepTimerFinishCurrentTrack(bool value) async {
    _settings = _settings.copyWith(sleepTimerFinishCurrentTrack: value);
    await _save();
  }

  /// 播放提示横幅（切歌 / 恢复播放）是否开启（默认开）。
  bool get showPlaybackNotification => _settings.showPlaybackNotification;

  /// 持久化播放提示开关。
  ///
  /// 通知服务每次触发都现读本设置，因此改完即时生效（无需通知服务）。
  Future<void> setShowPlaybackNotification(bool value) async {
    _settings = _settings.copyWith(showPlaybackNotification: value);
    await _save();
  }

  /// 播放音量（0.0~1.0）。
  double get volume => _settings.volume;

  /// 持久化音量设置。
  Future<void> setVolume(double value) async {
    _settings = _settings.copyWith(volume: value.clamp(0.0, 1.0).toDouble());
    await _save();
  }

  /// 歌词字号档位（小/中/大）。
  LyricTextSize get lyricTextSize =>
      LyricTextSize.fromName(_settings.lyricTextSize);

  /// 持久化歌词字号档位（播放页歌词菜单修改时写盘）。
  Future<void> setLyricTextSize(LyricTextSize size) async {
    _settings = _settings.copyWith(lyricTextSize: size.name);
    await _save();
  }

  /// 歌词是否显示翻译副行。
  bool get showTranslation => _settings.showTranslation;

  /// 持久化歌词翻译显示开关（播放页歌词菜单修改时写盘）。
  Future<void> setShowTranslation(bool value) async {
    _settings = _settings.copyWith(showTranslation: value);
    await _save();
  }

  /// 歌词逐字填充（高亮遮罩）。
  bool get lyricWordHighlight => _settings.lyricWordHighlight;

  Future<void> setLyricWordHighlight(bool value) async {
    _settings = _settings.copyWith(lyricWordHighlight: value);
    await _save();
  }

  /// 歌词逐字上弹（Word Pop）。
  bool get lyricWordLift => _settings.lyricWordLift;

  Future<void> setLyricWordLift(bool value) async {
    _settings = _settings.copyWith(lyricWordLift: value);
    await _save();
  }

  /// 行间波浪（整行依次错位 + 起伏）。
  bool get lyricLineWave => _settings.lyricLineWave;

  Future<void> setLyricLineWave(bool value) async {
    _settings = _settings.copyWith(lyricLineWave: value);
    await _save();
  }

  /// 距离模糊档位（关/轻/标准）。
  LyricDistanceBlurLevel get lyricDistanceBlur =>
      LyricDistanceBlurLevel.fromName(_settings.lyricDistanceBlur);

  Future<void> setLyricDistanceBlur(LyricDistanceBlurLevel level) async {
    _settings = _settings.copyWith(lyricDistanceBlur: level.name);
    await _save();
  }

  /// 是否显示前奏/间奏倒计时圆点。
  bool get lyricCountdown => _settings.lyricCountdown;

  Future<void> setLyricCountdown(bool value) async {
    _settings = _settings.copyWith(lyricCountdown: value);
    await _save();
  }

  /// 文本效果强度（默认/强）。
  LyricEffectStrength get lyricEffectStrength =>
      LyricEffectStrength.fromName(_settings.lyricEffectStrength);

  Future<void> setLyricEffectStrength(LyricEffectStrength strength) async {
    _settings = _settings.copyWith(lyricEffectStrength: strength.name);
    await _save();
  }

  /// 切句动画风格。
  LyricLineTransitionStyle get lyricLineTransition =>
      LyricLineTransitionStyle.fromName(_settings.lyricLineTransition);

  Future<void> setLyricLineTransition(LyricLineTransitionStyle style) async {
    _settings = _settings.copyWith(lyricLineTransition: style.name);
    await _save();
  }

  /// 「滑入」的对齐方向。
  LyricSlideAlignment get lyricSlideAlignment =>
      LyricSlideAlignment.fromName(_settings.lyricSlideAlignment);

  Future<void> setLyricSlideAlignment(LyricSlideAlignment alignment) async {
    _settings = _settings.copyWith(lyricSlideAlignment: alignment.name);
    await _save();
  }

  /// 底栏「按播放进度填充」效果是否开启（默认开）。
  bool get nowPlayingBarFill => _settings.nowPlayingBarFill;

  /// 底栏填充开关变化通知（`NowPlayingBar._PlaybackFill` 监听，开/关即时生效）。
  final ValueNotifier<bool> nowPlayingBarFillNotifier = ValueNotifier<bool>(
    true,
  );

  /// 持久化底栏填充开关并广播变化。
  Future<void> setNowPlayingBarFill(bool value) async {
    _settings = _settings.copyWith(nowPlayingBarFill: value);
    nowPlayingBarFillNotifier.value = value;
    await _save();
  }

  /// 歌曲列表显示密度（默认舒适档；老配置缺失该键）。
  ListDensity get listDensity => ListDensity.fromName(_settings.listDensity);

  /// 列表密度变化通知：驱动列表页**局部**重建（`ListDensityBuilder`）。
  ///
  /// 不走 `MaterialApp` 整树重建：`ShellPage` 的保活页是缓存的同一 widget 实例
  /// （`late final _artistsPage`，参数恒定），父级重建会被 identical-widget 短路
  /// 吃掉，整树重建并不能保证它们真的 build（见 `docs/Pitfalls.md` C21）。
  final ValueNotifier<ListDensity> listDensityNotifier =
      ValueNotifier<ListDensity>(ListDensity.comfortable);

  /// 持久化列表密度并广播变化。
  Future<void> setListDensity(ListDensity density) async {
    _settings = _settings.copyWith(listDensity: density.name);
    listDensityNotifier.value = density;
    await _save();
  }

  /// 封面网格尺寸档位（默认中档；老配置缺该键）。
  GridSize get gridSize => GridSize.fromName(_settings.gridSize);

  /// 网格尺寸变化通知：驱动专辑 / 播放列表网格**局部**重建（`GridSizeBuilder`）。
  ///
  /// 与 [listDensityNotifier] 同理，不能指望父级整树重建把新值传进保活页。
  final ValueNotifier<GridSize> gridSizeNotifier = ValueNotifier<GridSize>(
    GridSize.medium,
  );

  /// 持久化网格尺寸并广播变化。
  Future<void> setGridSize(GridSize size) async {
    _settings = _settings.copyWith(gridSize: size.name);
    gridSizeNotifier.value = size;
    await _save();
  }

  Future<void> initialize() async {
    if (_initialized) return;

    final dir = await getApplicationDocumentsDirectory();
    _filePath = p.join(dir.path, 'settings.json');

    final file = File(_filePath);
    if (await file.exists()) {
      try {
        final content = await file.readAsString();
        final json = jsonDecode(content) as Map<String, dynamic>;
        _settings = AppSettings.fromJson(json);
      } catch (e, s) {
        // 文件损坏（例如写盘中断留下截断内容）：备份后用默认设置继续启动，
        // 避免整个应用因配置解析失败而进入启动错误页且无法自救。
        AppLogger.warning(
          'Settings',
          'settings.json unreadable; falling back to defaults',
          e,
          s,
        );
        _settings = const AppSettings();
        try {
          await file.rename('$_filePath.corrupt');
        } catch (e2) {
          AppLogger.warning(
            'Settings',
            'failed to back up corrupt settings.json',
            e2,
          );
        }
        await _save();
      }
    } else {
      _settings = const AppSettings();
      await _save();
    }

    // 同步主题模式：启动读取持久化值并通知 MaterialApp。
    themeModeNotifier.value = _themeModeFromName(_settings.themeMode);

    // 同步界面语言（默认跟随系统；旧配置缺失该键时保持 null）。
    localeNotifier.value = appLocaleFromName(_settings.locale);

    // 同步主题色（默认石墨灰；老配置文件缺失该键时保持默认）。
    accentColorNotifier.value = AccentColor.fromName(_settings.accentColor);

    // 同步底栏填充开关（默认开；老配置文件缺失该键时保持 true）。
    nowPlayingBarFillNotifier.value = _settings.nowPlayingBarFill;

    // 同步列表密度（默认舒适档；老配置文件缺失该键时保持默认）。
    listDensityNotifier.value = listDensity;

    // 同步网格尺寸（默认中档；老配置文件缺失该键时保持默认）。
    gridSizeNotifier.value = gridSize;

    _initialized = true;
  }

  /// 串行、原子地持久化设置。
  ///
  /// - 串行链：并发调用不会互相交错覆盖；
  /// - temp + rename：写盘中途被杀不会留下截断的 settings.json；
  /// - 失败只记日志不向外抛：配置写失败不应让调用方崩溃。
  Future<void> _save() {
    _saveChain = _saveChain.then((_) => _writeSettingsAtomically()).catchError((
      Object e,
      StackTrace s,
    ) {
      AppLogger.warning('Settings', 'failed to persist settings.json', e, s);
    });
    return _saveChain;
  }

  Future<void> _writeSettingsAtomically() async {
    final content = const JsonEncoder.withIndent(
      '  ',
    ).convert(_settings.toJson());
    final tmp = File('$_filePath.tmp');
    await tmp.writeAsString(content, flush: true);
    final file = File(_filePath);
    // Windows 上 rename 到已存在文件会失败，需先删除；POSIX 上 rename 覆盖
    // 本身是原子的（不先删，避免「删后失败」丢配置的窗口）。
    if (Platform.isWindows && await file.exists()) {
      await file.delete();
    }
    await tmp.rename(file.path);
  }

  /// Adds a music folder with an optional security-scoped [bookmark].
  Future<void> addMusicFolder(String path, {String bookmark = ''}) async {
    _settings = _settings.addMusicFolder(
      MusicFolder(path: path, bookmark: bookmark),
    );
    await _save();
  }

  Future<void> removeMusicFolder(String path) async {
    _settings = _settings.removeMusicFolder(path);
    await _save();
  }

  /// 更新已有音乐文件夹的 security-scoped bookmark（重新授权后调用）。
  ///
  /// 与 [addMusicFolder] 不同，路径已存在时也会更新 bookmark，
  /// 用于修复失效的 macOS 沙箱权限。
  Future<void> updateMusicFolderBookmark(String path, String bookmark) async {
    _settings = _settings.copyWith(
      musicFolders: [
        for (final f in _settings.musicFolders)
          if (f.path == path)
            MusicFolder(path: f.path, bookmark: bookmark)
          else
            f,
      ],
    );
    await _save();
  }

  /// 主题模式（跟随系统/浅色/深色）。
  ///
  /// [AppSettings.themeMode] 持久化为字符串（'system'/'light'/'dark'），
  /// 这里解析成 [ThemeMode] 供 MaterialApp 使用。
  ThemeMode get themeMode => _themeModeFromName(_settings.themeMode);

  /// 主题模式变化通知：设置页切换后驱动 [MaterialApp] 重建。
  final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(
    ThemeMode.system,
  );

  /// 持久化主题模式并广播变化（触发 [MaterialApp] 切换主题）。
  Future<void> setThemeMode(ThemeMode mode) async {
    _settings = _settings.copyWith(themeMode: mode.name);
    themeModeNotifier.value = mode;
    await _save();
  }

  /// 界面语言持久化名（`'system'` / `'en'` / `'zh'`）。
  String get localeName => _settings.locale;

  /// 界面语言覆盖值；`'system'` 返回 null，交给 MaterialApp 按系统解析。
  Locale? get localeOverride => appLocaleFromName(_settings.locale);

  /// 界面语言变化通知：设置页切换后驱动 [MaterialApp] 重建。
  final ValueNotifier<Locale?> localeNotifier = ValueNotifier<Locale?>(null);

  /// 持久化界面语言并广播变化（触发 [MaterialApp] 切换语言）。
  Future<void> setLocale(String locale) async {
    final name = normalizeAppLocaleName(locale);
    _settings = _settings.copyWith(locale: name);
    localeNotifier.value = appLocaleFromName(name);
    await _save();
  }

  /// 界面强调色（预设色板 / 跟随系统）。
  ///
  /// [AppSettings.accentColor] 持久化为字符串（[AccentColor.name]），
  /// 这里解析成 [AccentColor] 供 MaterialApp 决定 seed。
  AccentColor get accentColor => AccentColor.fromName(_settings.accentColor);

  /// 主题色变化通知：设置页切换后驱动 [MaterialApp] 重建换肤。
  final ValueNotifier<AccentColor> accentColorNotifier =
      ValueNotifier<AccentColor>(AccentColor.graphite);

  /// 持久化主题色并广播变化（触发 [MaterialApp] 换肤）。
  Future<void> setAccentColor(AccentColor color) async {
    _settings = _settings.copyWith(accentColor: color.name);
    accentColorNotifier.value = color;
    await _save();
  }

  static ThemeMode _themeModeFromName(String name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
