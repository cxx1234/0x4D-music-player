import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/services/service_locator.dart';
import '../../core/utils/duration_format.dart';
import '../../core/utils/logger.dart';
import '../../l10n/l10n.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/detail_header.dart';
import '../../widgets/list_density_builder.dart';
import '../../widgets/detail_top_bar.dart';
import '../../widgets/song_tile.dart';
import '../song_info/song_info_dialog.dart';

/// "我的收藏"详情页：布局与播放列表详情一致（详情块 + 播放全部 + 列表），可取消喜欢。
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  List<Song> _songs = [];
  bool _loading = true;

  StreamSubscription<List<Song>>? _songsSub;

  /// 歌曲列表与可折叠详情块共用：滚过阈值即折叠详情块。
  final _scroll = ScrollController();

  /// 折叠进度：0 = 展开（顶栏不显示标题），1 = 折叠。
  final _titleOpacity = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    // 实时查询：取消喜欢、外部文件变化后列表自动更新。
    _songsSub = ServiceLocator.songRepo.watchFavoriteSongs().listen(
      _applySongs,
      onError: _onSongsError,
    );
  }

  void _applySongs(List<Song> songs) {
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _loading = false;
    });
  }

  void _onSongsError(Object error, StackTrace stackTrace) {
    AppLogger.error('DB', 'Favorites live query failed', error, stackTrace);
  }

  @override
  void dispose() {
    _songsSub?.cancel();
    _scroll.dispose();
    _titleOpacity.dispose();
    super.dispose();
  }

  Future<void> _unfavorite(Song song) async {
    await ServiceLocator.songRepo.toggleFavorite(song.id);
  }

  void _playAll() {
    if (_songs.isNotEmpty) {
      ServiceLocator.player.playFromList(_songs, startIndex: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final player = ServiceLocator.player;

    return Scaffold(
      appBar: DetailTopBar(
        title: context.l10n.playlistFavorites,
        titleOpacity: _titleOpacity,
      ),
      body: ListenableBuilder(
        // uiListenable：切歌/播放态/队列变化均会重建列表高亮。
        listenable: player.uiListenable,
        builder: (context, _) {
          if (_loading) {
            return const LoadingState();
          }
          return Column(
            children: [
              // 可折叠详情块：滚动后吸附成一行「数量 · 总时长 + 播放全部」。
              CollapsibleDetailHeader(
                scrollController: _scroll,
                progress: _titleOpacity,
                coverBuilder: (size, radius) => Container(
                  color: theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.favorite,
                    size: size * 0.4,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                title: context.l10n.playlistFavorites,
                titleStyle: DetailHeaderTitleStyle.bold,
                info: detailInfoLabel(context.l10n, _songs),
                onPlayAll: _playAll,
                playAllEnabled: _songs.isNotEmpty,
              ),
              if (_songs.isEmpty)
                _buildEmptyState(theme)
              else
                Expanded(
                  // 局部订阅密度，避免本页保持打开时改设置不生效。
                  child: ListDensityBuilder(
                    builder: (context, density) => Material(
                      type: MaterialType.transparency,
                      clipBehavior: Clip.hardEdge,
                      child: ListView.builder(
                        controller: _scroll,
                        padding: kDetailSongListPadding,
                        itemCount: _songs.length,
                        itemBuilder: (context, index) {
                          final song = _songs[index];
                          final isCurrent = song.id == player.currentSong?.id;
                          return SongTile(
                            song: song,
                            density: density,
                            isCurrentSong: isCurrent,
                            isPlaying: isCurrent && player.isPlaying,
                            onTap: () => ServiceLocator.player.playFromList(
                              _songs,
                              startIndex: index,
                            ),
                            menuBuilder: (song) => [
                              PopupMenuItem(
                                value: 'play',
                                child: Text(context.l10n.playerPlay),
                              ),
                              PopupMenuItem(
                                value: 'unfavorite',
                                child: Text(context.l10n.playerUnlike),
                              ),
                              PopupMenuItem(
                                value: 'info',
                                child: Text(context.l10n.songInfoTitle),
                              ),
                            ],
                            onMenuSelected: (song, value) async {
                              if (value == 'play') {
                                ServiceLocator.player.playFromList(
                                  _songs,
                                  startIndex: index,
                                );
                              } else if (value == 'unfavorite') {
                                _unfavorite(song);
                              } else if (value == 'info') {
                                await showSongInfoDialog(context, song.id);
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.favorite_border,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.playlistFavoritesEmpty,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.playlistFavoritesEmptyHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
