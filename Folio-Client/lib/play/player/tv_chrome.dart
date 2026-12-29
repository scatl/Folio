part of '../player_page.dart';

extension _TvChrome on _PlayerPageState {
  Widget _buildTvPlayerStage({
    required Duration shown,
    required double played,
    required double buffered,
    required double maxMillis,
  }) {
    final inset = tvOverscan(context);
    return Stack(
      children: [
        Positioned.fill(
          child: Video(
            controller: _controller,
            controls: NoVideoControls,
            subtitleViewConfiguration: const SubtitleViewConfiguration(
              padding: EdgeInsets.fromLTRB(64, 0, 64, 140),
              style: TextStyle(
                height: 1.35,
                fontSize: 30,
                color: Colors.white,
                backgroundColor: Color(0x99000000),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _toggleControls,
          ),
        ),
        if (_buffering && !_playing && _error == null)
          const Center(child: FolioLoading()),
        if (_error != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
          ),
        Positioned(
          key: const ValueKey('player-skip'),
          top: 0,
          bottom: 0,
          right: 18 + inset.right,
          child: Center(child: _buildSkipButton()),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _animatedControls(
            fromTop: true,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB3000000), Color(0x00000000)],
                ),
              ),
              child: Padding(
                padding: inset.copyWith(bottom: 12),
                child: Row(
                  children: [
                    TvFocus(
                      borderRadius: BorderRadius.circular(22),
                      onPressed: _exitPlayer,
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0x66000000),
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: FolioColors.ink, size: 22),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        _chromeTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: folioDisplay(size: 22, weight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _animatedControls(
            fromTop: false,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xE6000000), Color(0x00000000)],
                ),
              ),
              child: Padding(
                padding: inset.copyWith(top: 48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(formatDuration(shown), style: const TextStyle(color: FolioColors.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _tvScrubBar(
                            played: played,
                            buffered: buffered,
                            maxMillis: maxMillis,
                            autofocus: !_sidePanelOpen && _tvPreferScrubFocus,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(_endTimeLabel, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Spacer(),
                        if (_playlistMode || _showCatalog) ...[
                          _tvIconBtn(Icons.skip_previous_rounded, _playPrevious),
                          const SizedBox(width: 8),
                        ],
                        _tvIconBtn(Icons.replay_10_rounded, () => _skipBy(-10)),
                        const SizedBox(width: 12),
                        _tvIconBtn(
                          _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          _togglePlay,
                          autofocus: !_sidePanelOpen && !_tvPreferScrubFocus,
                          play: true,
                        ),
                        const SizedBox(width: 12),
                        _tvIconBtn(Icons.forward_10_rounded, () => _skipBy(10)),
                        if (_playlistMode || _showCatalog) ...[
                          const SizedBox(width: 8),
                          _tvIconBtn(Icons.skip_next_rounded, _playNext),
                        ],
                        const Spacer(),
                        _tvIconBtn(Icons.audiotrack_rounded, _showAudioTracks, hideAfter: false),
                        const SizedBox(width: 6),
                        _tvIconBtn(Icons.subtitles_outlined, _showSubtitles, hideAfter: false),
                        const SizedBox(width: 6),
                        _tvIconBtn(Icons.settings_outlined, _openSidePanel, hideAfter: false),
                        if (_playlistMode || _showCatalog) ...[
                          const SizedBox(width: 6),
                          _tvIconBtn(
                            _playlistMode ? Icons.queue_music_rounded : Icons.view_list_rounded,
                            _openCatalogPanel,
                            hideAfter: false,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tvScrubBar({
    required double played,
    required double buffered,
    required double maxMillis,
    bool autofocus = false,
  }) {
    final p = maxMillis <= 0 ? 0.0 : (played / maxMillis).clamp(0.0, 1.0);
    final b = maxMillis <= 0 ? 0.0 : (buffered / maxMillis).clamp(0.0, 1.0);
    return Focus(
      autofocus: autofocus,
      onFocusChange: (_) => _update(() {}),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          unawaited(_skipBy(-10));
          _scheduleHide();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          unawaited(_skipBy(10));
          _scheduleHide();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (context) {
          final focused = Focus.of(context).hasFocus;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: focused ? FolioColors.copper : Colors.transparent, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: focused ? 8 : 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Color(0x33FFFFFF)),
                    FractionallySizedBox(
                      widthFactor: b,
                      alignment: Alignment.centerLeft,
                      child: const ColoredBox(color: Color(0x59FFFFFF)),
                    ),
                    FractionallySizedBox(
                      widthFactor: p,
                      alignment: Alignment.centerLeft,
                      child: const ColoredBox(color: FolioColors.copper),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tvIconBtn(
    IconData icon,
    VoidCallback onPressed, {
    bool autofocus = false,
    bool play = false,
    bool hideAfter = true,
  }) {
    final size = play ? 62.0 : 46.0;
    return TvFocus(
      autofocus: autofocus,
      borderRadius: BorderRadius.circular(size / 2 + 4),
      scale: 1.08,
      inset: 2,
      onPressed: () {
        onPressed();
        if (hideAfter) _scheduleHide();
      },
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: play ? FolioColors.ink : const Color(0x33FFFFFF),
        ),
        child: Icon(
          icon,
          size: play ? 34 : 26,
          color: play ? const Color(0xFF121212) : FolioColors.ink,
        ),
      ),
    );
  }
}
