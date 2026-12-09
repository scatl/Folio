part of '../player_page.dart';

extension _PlayerInfoSheet on _PlayerPageState {
  Future<String?> _playerProperty(String name) async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return null;
    try {
      final value = (await platform.getProperty(name)).trim();
      if (!_usefulInfo(value)) return null;
      return value;
    } catch (_) {
      return null;
    }
  }

  bool _usefulInfo(String value) {
    final text = value.trim().toLowerCase();
    return text.isNotEmpty &&
        text != 'auto' &&
        text != 'unknown' &&
        text != 'none' &&
        text != 'nil' &&
        text != 'n/a' &&
        text != 'nan' &&
        text != 'undefined';
  }

  Future<Map<String, String>> _playerProperties(List<String> names) async {
    final values = await Future.wait(names.map(_playerProperty));
    return {
      for (var i = 0; i < names.length; i++)
        if (values[i] != null) names[i]: values[i]!,
    };
  }

  String _info(Map<String, String> props, String name) => props[name] ?? '';

  String _bitrateText(num? bitsPerSecond) {
    if (bitsPerSecond == null || bitsPerSecond <= 0) return '';
    if (bitsPerSecond >= 1000000) {
      return '${(bitsPerSecond / 1000000).toStringAsFixed(2)} Mbps';
    }
    if (bitsPerSecond >= 1000) {
      return '${(bitsPerSecond / 1000).toStringAsFixed(0)} kbps';
    }
    return '${bitsPerSecond.round()} bps';
  }

  String _bitrateProp(String? raw) {
    return _bitrateText(double.tryParse(raw ?? ''));
  }

  String _fpsText(double? fps) {
    if (fps == null || fps <= 0) return '';
    if (fps == fps.roundToDouble()) return '${fps.round()} fps';
    return '${fps.toStringAsFixed(3)} fps';
  }

  String _fpsProp(String? raw) => _fpsText(double.tryParse(raw ?? ''));

  String _sizeText(int? width, int? height) {
    if (width == null || height == null || width <= 0 || height <= 0) return '';
    return '$width×$height';
  }

  String _aspectText(String? raw) {
    final aspect = double.tryParse(raw ?? '');
    if (aspect == null || aspect <= 0) return '';
    const named = <(double, String)>[
      (1.778, '16:9'),
      (1.333, '4:3'),
      (2.333, '21:9'),
      (2.39, '2.39:1'),
      (2.35, '2.35:1'),
      (1.85, '1.85:1'),
    ];
    for (final entry in named) {
      if ((aspect - entry.$1).abs() < 0.03) return '${entry.$2} ($aspect)';
    }
    return aspect.toStringAsFixed(3);
  }

  Future<void> _showMediaInfo() async {
    final embed = _embedSettingsInSidePanel;
    if (embed) {
      _panelInfoLoading = true;
      _panelInfoRows = const [];
      _openSidePanelPage(_SplitKind.info);
    }
    final accent = Theme.of(context).colorScheme.primary;
    const names = [
      'file-format',
      'file-size',
      'container-fps',
      'estimated-vf-fps',
      'video-bitrate',
      'audio-bitrate',
      'video-codec',
      'audio-codec',
      'hwdec-current',
      'current-ao',
      'video-params/pixelformat',
      'video-params/hw-pixelformat',
      'video-params/colormatrix',
      'video-params/colorlevels',
      'video-params/primaries',
      'video-params/gamma',
      'video-params/sig-peak',
      'video-params/light',
      'video-params/chroma-location',
      'video-params/rotate',
      'video-params/aspect',
      'video-params/par',
      'video-params/average-bpp',
      'video-params/w',
      'video-params/h',
      'video-params/dw',
      'video-params/dh',
      'video-params/alpha',
      'audio-params/format',
      'audio-params/samplerate',
      'audio-params/hr-channels',
      'audio-out-params/samplerate',
      'audio-out-params/hr-channels',
      'audio-out-params/format',
      'current-tracks/video/codec',
      'current-tracks/video/demux-w',
      'current-tracks/video/demux-h',
      'current-tracks/video/demux-fps',
      'current-tracks/video/demux-bitrate',
      'current-tracks/video/lang',
      'current-tracks/video/title',
      'current-tracks/video/decoder-desc',
      'current-tracks/audio/codec',
      'current-tracks/audio/demux-samplerate',
      'current-tracks/audio/demux-bitrate',
      'current-tracks/audio/demux-channels',
      'current-tracks/audio/demux-channel-count',
      'current-tracks/audio/lang',
      'current-tracks/audio/title',
      'current-tracks/audio/decoder-desc',
      'current-tracks/sub/codec',
      'current-tracks/sub/lang',
      'current-tracks/sub/title',
      'metadata/title',
    ];
    final props = await _playerProperties(names);
    if (!mounted) return;

    final state = _player.state;
    final video = state.track.video;
    final videoParams = state.videoParams;
    final fileSize = int.tryParse(_info(props, 'file-size').split('.').first);
    final sourceSize = _sizeText(
      int.tryParse(_info(props, 'current-tracks/video/demux-w')) ?? video.w,
      int.tryParse(_info(props, 'current-tracks/video/demux-h')) ?? video.h,
    );
    final displaySize = _sizeText(
      int.tryParse(_info(props, 'video-params/dw')) ?? videoParams.dw,
      int.tryParse(_info(props, 'video-params/dh')) ?? videoParams.dh,
    );
    final frameSize = _sizeText(
      int.tryParse(_info(props, 'video-params/w')) ?? videoParams.w ?? state.width,
      int.tryParse(_info(props, 'video-params/h')) ?? videoParams.h ?? state.height,
    );
    final hwdec = props['hwdec-current'];
    final decoder = _info(props, 'current-tracks/video/decoder-desc');
    final videoDecoder = hwdec == null
        ? decoder
        : hwdec == 'no'
        ? (decoder.isEmpty ? _t('player.swDecode') : _t('player.swDecodeWith', {'decoder': decoder}))
        : (decoder.isEmpty
            ? _t('player.hwDecodeOnly', {'hwdec': hwdec})
            : _t('player.hwDecodeWith', {'hwdec': hwdec, 'decoder': decoder}));
    final containerFps = _fpsProp(props['container-fps']);
    final estimatedFps = _fpsProp(props['estimated-vf-fps']);
    final demuxFps = _fpsProp(props['current-tracks/video/demux-fps']);
    final fps = demuxFps.isNotEmpty
        ? demuxFps
        : _fpsText(video.fps).isNotEmpty
        ? _fpsText(video.fps)
        : containerFps;
    final subtitle = _activeSubtitle ??
        (state.track.subtitle.id == 'no' ||
                state.track.subtitle.id.isEmpty ||
                state.track.subtitle.id == 'auto'
            ? null
            : _subtitleLabel(state.track.subtitle));
    final videos = state.tracks.video
        .where((track) => track.id != 'auto' && track.id != 'no')
        .toList();
    final audios = state.tracks.audio
        .where((track) => track.id != 'auto' && track.id != 'no')
        .toList();
    final subtitles = state.tracks.subtitle
        .where(
          (track) =>
              track.id != 'auto' &&
              track.id != 'no' &&
              !track.data &&
              !track.uri &&
              !_isExternalSubtitle(track),
        )
        .toList();
    final audioId = await _currentAudioId(audios);

    final rows = <(String, String)>[];
    String? section;
    void add(String name, String label, String? value) {
      final text = value?.trim() ?? '';
      if (!_usefulInfo(text) || text == '0' || text.toLowerCase() == 'no') {
        return;
      }
      if (section != name) {
        rows.add((name, ''));
        section = name;
      }
      rows.add((label, text));
    }

    add(_t('player.info.file'), _t('player.info.fileName'), _fileName);
    add(_t('player.info.file'), _t('player.info.title'), props['metadata/title']);
    add(_t('player.info.file'), _t('player.info.format'), props['file-format']);
    add(_t('player.info.file'), _t('player.info.size'), fileSize == null ? '' : formatBytes(fileSize));
    add(_t('player.info.file'), _t('player.info.duration'), _duration > Duration.zero ? formatDuration(_duration) : '');
    add(_t('player.info.file'), _t('player.info.position'), formatDuration(_scrubbing ? _seekPreview : _position));
    add(_t('player.info.file'), _t('player.info.rate'), state.rate == 1 ? '' : '${state.rate}×');
    add(
      _t('player.info.file'),
      _t('player.info.buffer'),
      state.buffer > Duration.zero ? formatDuration(state.buffer) : '',
    );

    add(_t('player.info.video'), _t('player.info.resolution'), sourceSize.isNotEmpty ? sourceSize : frameSize);
    if (displaySize.isNotEmpty && displaySize != sourceSize && displaySize != frameSize) {
      add(_t('player.info.video'), _t('player.info.displaySize'), displaySize);
    }
    add(_t('player.info.video'), _t('player.info.codec'), props['video-codec'] ?? video.codec);
    add(_t('player.info.video'), _t('player.info.fps'), fps);
    if (estimatedFps.isNotEmpty && estimatedFps != fps) {
      add(_t('player.info.video'), _t('player.info.estimatedFps'), estimatedFps);
    }
    add(
      _t('player.info.video'),
      _t('player.info.bitrate'),
      _bitrateProp(
        props['current-tracks/video/demux-bitrate'] ?? props['video-bitrate'],
      ).isNotEmpty
          ? _bitrateProp(
              props['current-tracks/video/demux-bitrate'] ?? props['video-bitrate'],
            )
          : _bitrateText(video.bitrate?.toDouble()),
    );
    add(
      _t('player.info.video'),
      _t('player.info.pixelFormat'),
      props['video-params/pixelformat'] ?? videoParams.pixelformat,
    );
    add(
      _t('player.info.video'),
      _t('player.info.hwPixelFormat'),
      props['video-params/hw-pixelformat'] ?? videoParams.hwPixelformat,
    );
    add(_t('player.info.video'), _t('player.info.aspect'), _aspectText(props['video-params/aspect']));
    final par = props['video-params/par'];
    if (par != null && par != '1' && par != '1.000000') add(_t('player.info.video'), _t('player.info.par'), par);
    final rotate = props['video-params/rotate'];
    if (rotate != null && rotate != '0') add(_t('player.info.video'), _t('player.info.rotate'), '$rotate°');
    add(_t('player.info.video'), _t('player.info.colormatrix'), props['video-params/colormatrix']);
    add(_t('player.info.video'), _t('player.info.primaries'), props['video-params/primaries']);
    add(_t('player.info.video'), _t('player.info.gamma'), props['video-params/gamma']);
    add(_t('player.info.video'), _t('player.info.colorlevels'), props['video-params/colorlevels']);
    add(_t('player.info.video'), _t('player.info.chroma'), props['video-params/chroma-location']);
    add(_t('player.info.video'), _t('player.info.sigPeak'), props['video-params/sig-peak']);
    add(_t('player.info.video'), _t('player.info.light'), props['video-params/light']);
    add(_t('player.info.video'), _t('player.info.bpp'), props['video-params/average-bpp']);
    add(_t('player.info.video'), _t('player.info.alpha'), props['video-params/alpha']);
    add(_t('player.info.video'), _t('player.info.decode'), videoDecoder);
    add(_t('player.info.video'), _t('player.info.title'), props['current-tracks/video/title'] ?? video.title);
    add(_t('player.info.video'), _t('player.info.language'), props['current-tracks/video/lang'] ?? video.language);
    if (videos.length > 1) add(_t('player.info.video'), _t('player.info.trackCount'), '${videos.length}');

    add(_t('player.info.audio'), _t('player.info.outChannels'), props['audio-out-params/hr-channels']);
    final outRate = props['audio-out-params/samplerate'];
    add(_t('player.info.audio'), _t('player.info.outSampleRate'), outRate == null ? '' : '$outRate Hz');
    add(_t('player.info.audio'), _t('player.info.outFormat'), props['audio-out-params/format']);
    add(_t('player.info.audio'), _t('player.info.outDevice'), props['current-ao']);
    if (audios.isEmpty) {
      add(_t('player.info.audio'), _t('player.audioTrack'), _t('player.info.noAudio'));
    } else {
      for (var i = 0; i < audios.length; i++) {
        final track = audios[i];
        final current = track.id == audioId;
        add(
          _t('player.info.audio'),
          current
              ? _t('player.info.audioTrackCurrent', {'n': i + 1})
              : _t('player.info.audioTrackN', {'n': i + 1}),
          _audioSummary(track),
        );
      }
    }

    if (subtitles.isEmpty && _externalSubtitles.isEmpty && subtitle == null) {
      add(_t('player.info.subtitles'), _t('player.info.current'), _t('player.info.off'));
    } else {
      for (var i = 0; i < subtitles.length; i++) {
        final track = subtitles[i];
        final current = subtitle == null
            ? track.id == state.track.subtitle.id ||
                _subtitleLabel(track) == _activeSubtitle
            : _subtitleLabel(track) == subtitle || track.id == subtitle;
        add(
          _t('player.info.subtitles'),
          current
              ? _t('player.info.subtitleCurrent', {'n': i + 1})
              : _t('player.info.subtitleN', {'n': i + 1}),
          _subtitleSummary(track),
        );
      }
      var externalIndex = 0;
      for (final name in _externalSubtitles) {
        externalIndex++;
        add(
          _t('player.info.subtitles'),
          name == _activeSubtitle
              ? _t('player.info.externalCurrent', {'n': externalIndex})
              : _t('player.info.externalN', {'n': externalIndex}),
          name,
        );
      }
    }

    if (embed) {
      _panelInfoRows = rows;
      _panelInfoLoading = false;
      if (_sidePanel == _SplitKind.info) _update(() {});
      return;
    }

    await _showSheet(
      maxHeightFactor: 0.72,
      (context) => _mediaInfoList(rows: rows, showTitle: true, accent: accent),
    );
  }

  Widget _buildInfoPanel() {
    if (_panelInfoLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    return _mediaInfoList(
      rows: _panelInfoRows,
      showTitle: false,
      accent: Theme.of(context).colorScheme.primary,
    );
  }

  Widget _mediaInfoList({
    required List<(String, String)> rows,
    required bool showTitle,
    required Color accent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = TextStyle(
      fontSize: 12,
      height: 1.25,
      color: scheme.onSurface.withValues(alpha: 0.55),
    );
    final valueStyle = TextStyle(
      fontSize: 13,
      height: 1.3,
      color: scheme.onSurface.withValues(alpha: 0.92),
    );
    final sectionStyle = TextStyle(
      fontSize: 12,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: accent,
    );
    final titleOffset = showTitle ? 1 : 0;
    return ListView.builder(
      shrinkWrap: showTitle,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      itemCount: rows.length + titleOffset,
      itemBuilder: (context, index) {
        if (showTitle && index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _t('player.mediaInfo'),
              style: TextStyle(
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface.withValues(alpha: 0.9),
              ),
            ),
          );
        }
        final row = rows[index - titleOffset];
        if (row.$2.isEmpty) {
          return Padding(
            padding: EdgeInsets.only(
              top: index == titleOffset ? 0 : 12,
              bottom: 6,
            ),
            child: Text(row.$1, style: sectionStyle),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 88, child: Text(row.$1, style: labelStyle)),
              const SizedBox(width: 8),
              Expanded(child: Text(row.$2, style: valueStyle)),
            ],
          ),
        );
      },
    );
  }
}
