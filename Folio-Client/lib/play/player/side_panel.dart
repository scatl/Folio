part of '../player_page.dart';

/// 分屏会话页。设置菜单 / 子设置 / 选集共用同一宿主。
enum _SplitKind { menu, audio, subtitle, quality, rate, skip, decode, info, catalog, playlist }

extension _PlayerSidePanel on _PlayerPageState {
  bool get _isLandscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  bool get _sidePanelOpen => _sidePanel != null;

  /// 横屏用侧栏；竖屏仍用 bottom sheet。
  bool get _embedSettingsInSidePanel => _isLandscape;

  double _sidePanelWidth(double totalWidth) =>
      (totalWidth * 0.38).clamp(280.0, 360.0);

  double get _gestureWidth {
    final size = MediaQuery.sizeOf(context);
    if (!_isLandscape) return size.width;
    final t = Curves.easeOutCubic.transform(_sidePanelAnim.value);
    if (t <= 0) return size.width;
    return size.width - _sidePanelWidth(size.width) * t;
  }

  /// 画面自己的安全区。分屏从右侧盖上来之后，屏幕右缘的刘海不再算进画面。
  EdgeInsets _stageEdgePadding({bool top = true, bool bottom = true}) {
    final inset = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final t = Curves.easeOutCubic.transform(_sidePanelAnim.value);
    final covered = _isLandscape ? _sidePanelWidth(size.width) * t : 0.0;
    final right = (inset.right - covered).clamp(0.0, inset.right);
    return EdgeInsets.only(
      left: inset.left,
      right: right,
      top: top ? inset.top : 0,
      bottom: bottom ? inset.bottom : 0,
    );
  }

  /// 分屏打开中或动画未收完时，顶栏隐藏「更多」。
  bool get _sidePanelChromeActive =>
      _sidePanel != null || _sidePanelAnim.value > 0;

  bool _isSplitRoot(_SplitKind kind) => kind == (_sidePanelRoot ?? _SplitKind.menu);

  void _queueSidePanelFocus() {
    void focusPanel() {
      if (!mounted || _sidePanel == null || !_sidePanelFocus.canRequestFocus) return;
      final next = _sidePanelFocus.traversalDescendants.where((node) => node.canRequestFocus).firstOrNull;
      (next ?? _sidePanelFocus).requestFocus();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusPanel();
      WidgetsBinding.instance.addPostFrameCallback((_) => focusPanel());
    });
  }

  /// 打开分屏根页（设置菜单、音轨或选集）。
  void _openSplit(_SplitKind kind) {
    _sidePanelPush = true;
    _hideTimer?.cancel();
    _update(() {
      _sidePanelRoot = kind;
      _sidePanel = kind;
      _showControls = true;
    });
    if (_sidePanelAnim.value == 0) {
      _sidePanelAnim.forward();
    }
    _queueSidePanelFocus();
  }

  void _openSidePanel() => _openSplit(_SplitKind.menu);

  void _closeSidePanel({bool animate = true}) {
    if (_sidePanel == null && _sidePanelAnim.value == 0) return;
    if (!animate) {
      _sidePanelAnim.value = 0;
      _update(() {
        _sidePanel = null;
        _sidePanelRoot = null;
      });
      if (_tvChromeFocus.canRequestFocus) _tvChromeFocus.requestFocus();
      if (_playing) _scheduleHide();
      return;
    }
    _sidePanelAnim.reverse().whenComplete(() {
      if (!mounted) return;
      if (_sidePanelAnim.value == 0) {
        _update(() {
          _sidePanel = null;
          _sidePanelRoot = null;
        });
        if (_tvChromeFocus.canRequestFocus) _tvChromeFocus.requestFocus();
        if (_playing) _scheduleHide();
      }
    });
  }

  /// 在已打开的分屏内推进子页（音轨等）。
  void _pushSplitPage(_SplitKind kind) {
    _sidePanelPush = true;
    _update(() => _sidePanel = kind);
    _queueSidePanelFocus();
  }

  /// 兼容旧调用名。侧栏未打开时直接作为分屏根页展开。
  void _openSidePanelPage(_SplitKind kind) {
    if (_sidePanel == null || _sidePanelAnim.value == 0) {
      _openSplit(kind);
    } else {
      _pushSplitPage(kind);
    }
  }

  void _sidePanelBack() {
    if (_sidePanel == null || _isSplitRoot(_sidePanel!)) {
      _closeSidePanel();
      return;
    }
    _sidePanelPush = false;
    _update(() => _sidePanel = _sidePanelRoot ?? _SplitKind.menu);
    _queueSidePanelFocus();
  }

  bool _handleSidePanelPop() {
    if (_sidePanel == null && _sidePanelAnim.value == 0) return false;
    if (_sidePanel == null || _isSplitRoot(_sidePanel!)) {
      _closeSidePanel();
    } else {
      _sidePanelBack();
    }
    return true;
  }

  String _sidePanelTitle(_SplitKind kind) => switch (kind) {
        _SplitKind.menu => folioTranslate('common.settings'),
        _SplitKind.audio => folioTranslate('player.audioTrack'),
        _SplitKind.subtitle => folioTranslate('player.subtitles'),
        _SplitKind.quality => folioTranslate('player.quality'),
        _SplitKind.rate => folioTranslate('player.speed'),
        _SplitKind.skip => folioTranslate('player.skipTitle'),
        _SplitKind.decode => folioTranslate('player.decode'),
        _SplitKind.info => folioTranslate('player.mediaInfo'),
        _SplitKind.catalog => folioTranslate('player.episodes'),
        _SplitKind.playlist => folioTranslate('player.playlist'),
      };

  Widget _buildSidePanel() {
    final kind = _sidePanel!;
    final scheme = Theme.of(context).colorScheme;
    final root = _isSplitRoot(kind);
    return Material(
      color: const Color(0xFF161A22),
      child: SafeArea(
        left: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (!root)
                    _tvPanelIcon(
                      tooltip: folioTranslate('common.backNav'),
                      onPressed: _sidePanelBack,
                      icon: Icons.arrow_back,
                    )
                  else
                    const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _sidePanelTitle(kind),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface.withValues(alpha: 0.92),
                      ),
                    ),
                  ),
                  if (kind == _SplitKind.catalog &&
                      _catalog?.isSeries == true) ...[
                    _tvPanelIcon(
                      tooltip: _catalogGridMode ? folioTranslate('player.listMode') : folioTranslate('player.gridMode'),
                      onPressed: () =>
                          _update(() => _catalogGridMode = !_catalogGridMode),
                      icon: _catalogGridMode
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                    ),
                  ],
                  _tvPanelIcon(
                    tooltip: folioTranslate('skip.off'),
                    onPressed: _closeSidePanel,
                    icon: Icons.close,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.onSurface.withValues(alpha: 0.08)),
            Expanded(child: _buildSidePanelBody(kind)),
          ],
        ),
      ),
    );
  }

  Widget _buildSidePanelBody(_SplitKind kind) {
    final push = _sidePanelPush;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            fit: StackFit.expand,
            children: [
              ...previousChildren,
              ?currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey(kind);
          final begin = incoming
              ? Offset(push ? 1.0 : -1.0, 0)
              : Offset(push ? -0.28 : 1.0, 0);
          return SlideTransition(
            position: Tween<Offset>(begin: begin, end: Offset.zero).animate(
              animation,
            ),
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0, 0.85),
              ),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(kind),
          child: switch (kind) {
            _SplitKind.menu => _buildSideMenu(),
            _SplitKind.audio => _buildAudioPanel(),
            _SplitKind.subtitle => _buildSubtitlePanel(),
            _SplitKind.quality => _buildQualityPanel(),
            _SplitKind.rate => _buildRatePanel(),
            _SplitKind.skip => _buildSkipPanel(),
            _SplitKind.decode => _buildDecodePanel(),
            _SplitKind.info => _buildInfoPanel(),
            _SplitKind.catalog => _buildCatalogPanel(),
            _SplitKind.playlist => _buildPlaylistPanel(),
          },
        ),
      ),
    );
  }

  Widget _buildSideMenu() {
    final landscape = _isLandscape;
    final scheme = Theme.of(context).colorScheme;
    final tv = tvUiEnabled(context);
    final items = <(IconData, String, VoidCallback)>[
      if (!tv)
        (
          landscape ? Icons.stay_current_portrait : Icons.stay_current_landscape,
          landscape ? folioTranslate('player.portrait') : folioTranslate('player.landscape'),
          () async {
            _closeSidePanel();
            await _toggleOrientation();
          },
        ),
      (Icons.audiotrack, folioTranslate('player.audioTrack'), _showAudioTracks),
      (Icons.subtitles_outlined, folioTranslate('videoInfo.subtitles'), _showSubtitles),
      (Icons.hd_outlined, '${folioTranslate('player.quality')}\n${_qualityLabel(_playbackQuality)}', _showPlaybackQuality),
      (Icons.speed, '${folioTranslate('player.speed')}\n${_rateLabel(_playbackRate)}', _showPlaybackRate),
      (Icons.skip_next, '${folioTranslate('player.skipTitle')}\n${skipModeLabel(_skipMode)}', _showSkipSettings),
      (
        _PlayerPageState._hardwareDecode ? Icons.memory : Icons.memory_outlined,
        _PlayerPageState._hardwareDecode ? folioTranslate('player.hwDecode') : folioTranslate('player.swDecode'),
        _showHardwareDecode,
      ),
      (Icons.info_outline, folioTranslate('player.mediaInfo'), _showMediaInfo),
    ];

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 96,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final (icon, label, onTap) = items[index];
        final body = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 26, color: scheme.onSurface.withValues(alpha: 0.78)),
              const SizedBox(height: 6),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.15,
                    color: scheme.onSurface.withValues(alpha: 0.88),
                  ),
                ),
              ),
            ],
          ),
        );
        if (tv) {
          return TvFocus(
            autofocus: index == 0,
            borderRadius: BorderRadius.circular(12),
            scale: 1.04,
            inset: 2,
            onPressed: onTap,
            child: Container(
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: body,
            ),
          );
        }
        return Material(
          color: scheme.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: body,
          ),
        );
      },
    );
  }

  Widget _tvPanelIcon({
    required String tooltip,
    required VoidCallback onPressed,
    required IconData icon,
  }) {
    if (!tvUiEnabled(context)) {
      return IconButton(tooltip: tooltip, onPressed: onPressed, icon: Icon(icon));
    }
    return TvFocus(
      borderRadius: BorderRadius.circular(22),
      scale: 1.06,
      inset: 2,
      onPressed: onPressed,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon),
      ),
    );
  }
}
