part of '../player_page.dart';

extension _PlayerPlayback on _PlayerPageState {
  Future<void> _loadBrightness() async {
    try {
      final value = await ScreenBrightness.instance.application;
      if (!mounted) return;
      _brightness = value.clamp(0.02, 1.0);
    } catch (_) {}
  }

  Future<void> _loadVolume() async {
    try {
      final value = await VolumeController.instance.getVolume();
      if (!mounted) return;
      _volume = value.clamp(0.0, 1.0);
    } catch (_) {}
  }

  void _showLocalPlaybackHint() {
    _localHintTimer?.cancel();
    unawaited(_localHintAnim.forward());
    _localHintTimer = Timer(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      unawaited(_localHintAnim.reverse());
    });
  }

  void _hideLocalPlaybackHint({bool animate = true}) {
    _localHintTimer?.cancel();
    _localHintTimer = null;
    if (!animate) {
      _localHintAnim.value = 0;
      return;
    }
    unawaited(_localHintAnim.reverse());
  }

  bool _openIsCurrent(int generation) =>
      mounted && generation == _openGeneration;

  Future<void> _applyHwdec() async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return;
    await platform.setProperty('hwdec', _PlayerPageState._hardwareDecode ? 'auto-safe' : 'no');
  }
  Future<void> _enrichPrepareMeta() async {
    final catalog = _catalog;
    if (catalog == null) return;
    final current = _prepareMeta;
    if (current != null && current.ratings.isNotEmpty && current.genres.isNotEmpty && current.year != null) {
      return;
    }
    try {
      final PlaybackPrepareMeta full;
      if (catalog.isSeries && catalog.seasonNumber != null && catalog.episodeNumber != null) {
        final detail = await widget.api.get(
          ApiPath.works.episode(catalog.workId, catalog.seasonNumber!, catalog.episodeNumber!),
          parser: jsonParser(EpisodeDetail.fromJson),
        );
        full = PlaybackPrepareMeta.fromEpisode(detail);
      } else {
        final work = await widget.api.get(
          ApiPath.works.one(catalog.workId),
          parser: jsonParser(WorkDetail.fromJson),
        );
        full = PlaybackPrepareMeta.fromWork(work);
      }
      if (!mounted) return;
      _update(() {
        _prepareMeta = PlaybackPrepareMeta(
          title: current?.title?.trim().isNotEmpty == true ? current!.title : full.title,
          subtitle: current?.subtitle?.trim().isNotEmpty == true ? current!.subtitle : full.subtitle,
          playbackTitle: current?.playbackTitle?.trim().isNotEmpty == true ? current!.playbackTitle : full.playbackTitle,
          kindLabel: full.kindLabel ?? current?.kindLabel,
          year: full.year ?? current?.year,
          runtimeLabel: full.runtimeLabel ?? current?.runtimeLabel,
          genres: full.genres.isNotEmpty ? full.genres : (current?.genres ?? const []),
          ratings: full.ratings.isNotEmpty ? full.ratings : (current?.ratings ?? const []),
        );
      });
    } catch (_) {}
  }

  Future<void> _loadPlaybackRules() async {
    try {
      final settings = await widget.api.get(
        ApiPath.settings.root,
        parser: jsonParser(AppSettings.fromJson),
      );
      _ignoreBelowMs = settings.playbackIgnoreBelowSeconds * 1000;
      _completeRemainingMs = settings.playbackCompleteRemainingSeconds * 1000;
    } on ApiFailure {
      // 读不到设置时沿用 10 秒 / 30 秒。
    }
  }

  Future<void> _prepareAndOpen() async {
    unawaited(_enrichPrepareMeta());
    try {
      await _loadPlaybackRules();
      await _ensureResumeHint();
      final startMs = _pendingResume?.inMilliseconds ?? 0;
      _playbackQuality = await readPlaybackQuality();
      await _closePlaybackSession();
      final local = await OfflineStore.completedVideo(_fileId);
      if (local != null) {
        _localPlayback = true;
        _contentUrl = Uri.file(local.path).toString();
        _headers = const {};
        _hls = false;
        _timelineOrigin = Duration.zero;
        _sessionId = null;
        _remoteStopped = false;
        _sourceHeight = null;
        final poster = await OfflineStore.posterPath(_fileId);
        if (poster != null) _posterUrl = poster;
      } else {
        _localPlayback = false;
        final media = await resolvePlaybackMedia(
          widget.api,
          _fileId,
          startMs: startMs,
          quality: _playbackQuality,
        );
        if (!mounted) {
          _sessionId = media.sessionId;
          await _closePlaybackSession();
          return;
        }
        _contentUrl = media.url;
        _headers = media.headers;
        _hls = media.hls;
        _timelineOrigin = Duration(milliseconds: media.originMs);
        _sessionId = media.sessionId;
        _remoteStopped = false;
        _armHeartbeat();
        _sourceHeight = media.sourceHeight;
        if (media.hls) {
          _pendingResume = null;
          final duration = media.durationMs;
          if (duration != null && duration > 0) {
            _duration = Duration(milliseconds: duration);
          }
        }
      }
      if (!mounted) {
        await _closePlaybackSession();
        return;
      }
      _update(() => _prepareError = null);
      // 底层先开播，准备页同时淡出。
      final opening = _open();
      await _prepareFade.animateTo(0, curve: Curves.easeOutCubic);
      if (!mounted) return;
      _update(() => _preparing = false);
      await opening;
      if (_localPlayback && mounted && _error == null) {
        _showLocalPlaybackHint();
      }
      await _loadFolderSubtitles();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? folioLocalizeMessage(error.message, error.args)
          : '$error';
      _update(() {
        _preparing = false;
        _prepareError = message;
      });
      _prepareFade.value = 1;
    }
  }

  Future<void> _ensureResumeHint() async {
    if (_pendingResume != null) return;
    final resume = await resolveResumePositionMs(widget.api, _fileId);
    if (resume != null && resume > 0) {
      _pendingResume = Duration(milliseconds: resume);
    }
  }

  void _armProgressTimer() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_reportProgress());
    });
  }

  void _armHeartbeat() {
    _heartbeatTimer?.cancel();
    final id = _sessionId;
    if (id == null || id.isEmpty) return;
    unawaited(_sendHeartbeat());
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      unawaited(_sendHeartbeat());
    });
  }

  String _stoppedMessage(String? reason) {
    return switch (reason) {
      'admin' => folioTranslate('error.playbackStoppedAdmin'),
      'replaced' => folioTranslate('error.playbackStoppedReplaced'),
      'idle' => folioTranslate('error.playbackStoppedIdle'),
      _ => folioTranslate('error.playbackStopped'),
    };
  }

  Future<void> _sendHeartbeat() async {
    final id = _sessionId;
    if (id == null || id.isEmpty) return;
    try {
      final beat = await widget.api.post(
        ApiPath.playback.sessionHeartbeat(id),
        data: {
          'positionMs': _position.inMilliseconds,
          'paused': !_playing,
        },
        parser: jsonParser(PlaybackHeartbeat.fromJson),
      );
      if (!mounted || _sessionId != id || beat.active) return;
      _heartbeatTimer?.cancel();
      _progressTimer?.cancel();
      _remoteStopped = true;
      try {
        await _player.pause();
      } catch (_) {}
      _update(() => _error = _stoppedMessage(beat.reason));
      await _closePlaybackSession();
    } catch (_) {}
  }

  Future<void> _reportProgress({bool force = false}) async {
    if (!_playbackReady && !force) return;
    final positionMs = _position.inMilliseconds;
    final durationMs = _duration.inMilliseconds;
    if (positionMs < _ignoreBelowMs) {
      final nearEnd = durationMs > 0 && durationMs - positionMs <= _completeRemainingMs;
      if (!nearEnd) return;
    }
    if (!force && (positionMs - _lastReportedMs).abs() < 2_000) return;
    _lastReportedMs = positionMs;
    await reportWatchProgress(
      widget.api,
      fileId: _fileId,
      positionMs: positionMs,
      durationMs: durationMs > 0 ? durationMs : null,
    );
  }

  /// 同页换源：保持侧栏/选集打开，重新走准备页。
  Future<void> _switchPlayback({
    required int fileId,
    required String fileName,
    String? posterUrl,
    PlaybackPrepareMeta? prepareMeta,
    PlaybackCatalogContext? catalog,
    int? resumePositionMs,
  }) async {
    await _reportProgress(force: true);
    _progressTimer?.cancel();
    ++_openGeneration;
    try {
      await _player.stop();
    } catch (_) {}
    _contentUrl = null;
    _headers = const {};
    _hls = false;
    _localPlayback = false;
    _hideLocalPlaybackHint(animate: false);
    _timelineOrigin = Duration.zero;
    _error = null;
    _rectAtOpen = _controller.rect.value;
    _frameReady = false;
    _playbackReady = false;
    _folderSubsReady = false;
    _didAutoPickSubtitle = false;
    _subtitles.clear();
    _downloadedSubtitles.clear();
    _externalSubtitles.clear();
    _activeSubtitle = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _buffered = Duration.zero;
    _lastReportedMs = -1;
    _pendingResume = resumePositionMs != null && resumePositionMs > 0
        ? Duration(milliseconds: resumePositionMs)
        : null;
    _fileId = fileId;
    _fileName = fileName;
    _segments = const [];
    _skipApplied.clear();
    _userHeldSkips.clear();
    _lastAutoPosMs = -1;
    _manualSeekGrace = null;
    _skipGeneration = 0;
    _segmentsLoadedFor = null;
    unawaited(_loadSegments());
    _posterUrl = posterUrl;
    _prepareMeta = prepareMeta;
    if (catalog != null) {
      final kindChanged = _catalog?.kind != catalog.kind;
      final workChanged = _catalog?.workId != catalog.workId;
      // 电影系列内切换保留 mates；换剧集作品或类型才整表重载。
      final reloadCatalog =
          kindChanged || (catalog.isSeries && workChanged);
      _catalog = catalog;
      if (reloadCatalog) {
        _catalogLoaded = false;
        _catalogOffline = false;
        _catalogMates = const [];
        _catalogSeasons = const [];
        _catalogError = null;
      }
    }
    _prepareFade.value = 1;
    _update(() {
      _preparing = true;
      _prepareError = null;
    });
    if (catalog != null && !_catalogLoaded) {
      _ensureCatalogLoaded();
    }
    await _prepareAndOpen();
  }

  Future<void> _closePlaybackSession() async {
    _heartbeatTimer?.cancel();
    final id = _sessionId;
    _sessionId = null;
    if (id == null || id.isEmpty) return;
    try {
      await widget.api.delete<bool>(
        ApiPath.playback.session(id),
        parser: (_) => true,
      );
    } catch (_) {}
  }

  Future<void> _seekMedia(Duration target) async {
    if (!_hls || _sessionId == null) {
      await _player.seek(target);
      return;
    }
    final origin = _timelineOrigin.inMilliseconds;
    final local = target.inMilliseconds - origin;
    final bufferedLocal = _buffered.inMilliseconds - origin;
    if (local >= 0 && local <= bufferedLocal + 1500) {
      await _player.seek(Duration(milliseconds: local));
      return;
    }
    final media = await seekPlaybackMedia(
      widget.api,
      _sessionId!,
      target.inMilliseconds,
      _headers,
    );
    if (!mounted) return;
    _timelineOrigin = Duration(milliseconds: media.originMs);
    _contentUrl = media.url;
    _headers = media.headers;
    await _player.open(Media(media.url, httpHeaders: _headers), play: true);
  }

  Future<void> _open() async {
    final url = _contentUrl;
    if (url == null || url.isEmpty) return;
    final generation = ++_openGeneration;
    _holdProgress = true;
    _rectAtOpen = _controller.rect.value;
    _frameReady = false;
    _playbackReady = false;
    final start = _pendingResume;
    _pendingResume = null;
    try {
      await _configureAudioOutput();
      await _configureCache();
      await _configureSubtitles();
      await _applyHwdec();
      if (!_openIsCurrent(generation)) return;
      await _openAt(url, start);
      if (!_openIsCurrent(generation)) return;
      await _player.setVolume(100);
      _holdProgress = false;
      await _player.play();
      if (_playbackRate != 1) await _player.setRate(_playbackRate);
      if (!_openIsCurrent(generation)) return;
      _playbackReady = true;
      _syncFrameReady();
      if (!_frameReady) {
        final rect = _controller.rect.value;
        if (rect != null && rect.width > 1 && rect.height > 1) _frameReady = true;
      }
      _armProgressTimer();
      await _maybeAutoSelectMatchedSubtitle();
    } catch (error) {
      if (!_openIsCurrent(generation)) return;
      _holdProgress = false;
      _update(() => _error = folioTranslate('player.cannotPlay', {'error': error}));
      await _closePlaybackSession();
    }
  }

  Future<void> _openAt(String url, Duration? start) async {
    final headers = _headers;
    try {
      await _player.open(Media(url, httpHeaders: headers, start: start), play: false);
    } catch (_) {
      if (start == null) rethrow;
      await _player.open(Media(url, httpHeaders: headers), play: false);
    }
  }

  Future<void> _configureAudioOutput() async {
    final platform = _player.platform;
    if (platform is! NativePlayer || !Platform.isAndroid) return;
    // OpenSL ES stays silent on 5.1 / 7.1 unless the stream is downmixed first.
    await platform.setProperty('ao', 'opensles');
    await platform.setProperty('audio-channels', 'stereo');
    await platform.setProperty('volume', '100');
  }

  Future<void> _configureCache() async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return;
    // Keep about 30 seconds ahead of the playhead, so 1:00 can buffer to 1:30.
    await platform.setProperty('demuxer-readahead-secs', '30');
    await platform.setProperty('demuxer-max-bytes', '268435456');
  }

  Future<void> _configureSubtitles() async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return;
    if (Platform.isAndroid) {
      final data = await rootBundle.load('assets/fonts/DroidSansFallback.ttf');
      final directory = Directory(
        '${(await getApplicationSupportDirectory()).path}/fonts',
      );
      await directory.create(recursive: true);
      final file = File('${directory.path}/DroidSansFallback.ttf');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (!await file.exists() || await file.length() != bytes.length) {
        await file.writeAsBytes(bytes, flush: true);
      }
      await platform.setProperty('sub-fonts-dir', directory.path);
      await platform.setProperty('sub-font', 'Droid Sans Fallback');
    }
    // libass draws onto the video frame. Keep this near mpv's default so
    // plain text and ASS styles stay readable without covering the picture.
    await platform.setProperty('sub-font-size', '48');
    await platform.setProperty('sub-scale', '1');
    await platform.setProperty('sub-ass-override', 'scale');
    await platform.setProperty('sub-border-size', '2');
    await platform.setProperty('sub-margin-y', '48');
  }

  Future<void> _loadPlaylistQueue() {
    final existing = _playlistLoadFuture;
    if (existing != null) return existing;
    final run = _fetchPlaylistQueue();
    _playlistLoadFuture = run;
    run.whenComplete(() {
      if (identical(_playlistLoadFuture, run)) _playlistLoadFuture = null;
    });
    return run;
  }

  Future<void> _fetchPlaylistQueue() async {
    final id = _playlistId;
    if (id == null) return;
    _playlistError = null;
    try {
      final rows = await widget.api.get(
        ApiPath.playlists.queue(id),
        parser: listParser(PlaylistQueueEntry.fromJson),
      );
      if (!mounted || _playlistId != id) return;
      _update(() {
        _playlistQueue = rows;
      });
    } on ApiFailure catch (error) {
      if (!mounted || _playlistId != id) return;
      _update(() {
        _playlistError = folioLocalizeMessage(error.message, error.args);
      });
    } catch (error) {
      if (!mounted || _playlistId != id) return;
      _update(() {
        _playlistError = '$error';
      });
    }
  }

  int _playlistIndex() {
    final byFile = _playlistQueue.indexWhere((entry) => entry.fileId == _fileId);
    if (byFile >= 0) return byFile;
    final workId = _playlistWorkId;
    if (workId == null) return -1;
    final season = _playlistSeason;
    final episode = _playlistEpisode;
    if (season != null && episode != null) {
      final byEpisode = _playlistQueue.indexWhere(
        (entry) => entry.workId == workId && entry.seasonNumber == season && entry.episodeNumber == episode,
      );
      if (byEpisode >= 0) return byEpisode;
    }
    return _playlistQueue.indexWhere((entry) => entry.kind != 'series' && entry.workId == workId);
  }

  Future<void> _playPlaylistEntry(PlaylistQueueEntry entry) async {
    if (entry.fileId == _fileId) return;
    _playlistWorkId = entry.workId;
    _playlistSeason = entry.seasonNumber;
    _playlistEpisode = entry.episodeNumber;
    int? resume;
    try {
      final progress = await widget.api.get(
        ApiPath.playback.progress,
        queryParameters: {'libraryFileId': entry.fileId},
        parser: jsonParser(PlaybackProgress.fromJson),
      );
      resume = progress.resumePositionMs;
    } on ApiFailure {
      resume = null;
    }
    if (!mounted) return;
    final series = entry.kind == 'series' && entry.seasonNumber != null && entry.episodeNumber != null;
    await _switchPlayback(
      fileId: entry.fileId,
      fileName: entry.fileName,
      posterUrl: entry.posterUrl ?? _posterUrl,
      resumePositionMs: resume,
      prepareMeta: PlaybackPrepareMeta(
        title: entry.workTitle,
        playbackTitle: series
            ? seriesPlaybackTitle(
                workTitle: entry.workTitle,
                seasonNumber: entry.seasonNumber!,
                episodeNumber: entry.episodeNumber!,
                episodeTitle: entry.episodeTitle,
              )
            : entry.workTitle,
        kindLabel: entry.kind == 'series' ? folioTranslate('common.series') : folioTranslate('common.movie'),
      ),
    );
  }

  Future<void> _playAdjacentPlaylist(int delta) async {
    if (_playlistQueue.isEmpty) await _loadPlaylistQueue();
    if (!mounted) return;
    if (_playlistQueue.isEmpty) {
      _toast(_playlistError ?? folioTranslate('player.playlistEmpty'));
      return;
    }
    final index = _playlistIndex();
    if (index < 0) {
      _toast(folioTranslate('player.notInPlaylist'));
      return;
    }
    final next = index + delta;
    if (next < 0 || next >= _playlistQueue.length) {
      _toast(delta > 0 ? folioTranslate('player.lastVideo') : folioTranslate('player.firstVideo'));
      return;
    }
    await _playPlaylistEntry(_playlistQueue[next]);
  }

  Future<void> _playNext() => _playAdjacent(1);

  Future<void> _playPrevious() => _playAdjacent(-1);

  Future<void> _playAdjacent(int delta) async {
    if (_playlistMode) {
      await _playAdjacentPlaylist(delta);
      return;
    }
    if (_catalog?.showCatalog != true) {
      _toast(delta > 0 ? folioTranslate('player.lastVideo') : folioTranslate('player.firstVideo'));
      return;
    }
    final ready = await _ensureCatalogReady();
    if (!mounted) return;
    if (!ready) {
      _toast(_catalogError ?? folioTranslate('player.catalogLoadFailed'));
      return;
    }
    final catalog = _catalog;
    if (catalog == null) {
      _toast(delta > 0 ? folioTranslate('player.lastVideo') : folioTranslate('player.firstVideo'));
      return;
    }
    if (catalog.isMovie) {
      await _playAdjacentMovie(delta);
    } else {
      await _playAdjacentEpisode(delta);
    }
  }

  Future<void> _playAdjacentMovie(int delta) async {
    final catalog = _catalog;
    if (catalog == null) return;
    final mates = _catalogMates;
    final idx = mates.indexWhere((mate) => mate.id == catalog.workId);
    if (idx < 0) {
      _toast(folioTranslate('player.notInCollection'));
      return;
    }
    var cursor = idx + delta;
    while (cursor >= 0 && cursor < mates.length) {
      final ok = await _playCatalogMovie(mates[cursor], pickFirstFile: true);
      if (!mounted) return;
      if (ok) return;
      cursor += delta;
    }
    _toast(delta > 0 ? folioTranslate('player.lastVideo') : folioTranslate('player.firstVideo'));
  }

  Future<void> _playAdjacentEpisode(int delta) async {
    final catalog = _catalog;
    if (catalog == null) return;
    final queue = <(int season, EpisodeRow episode)>[];
    for (final season in _catalogSeasons) {
      for (final episode in season.episodes) {
        if (episode.files.isNotEmpty) {
          queue.add((season.seasonNumber, episode));
        }
      }
    }
    if (queue.isEmpty) {
      _toast(folioTranslate('player.noEpisodes'));
      return;
    }
    final idx = queue.indexWhere(
      (item) =>
          item.$1 == catalog.seasonNumber &&
          item.$2.number == catalog.episodeNumber,
    );
    if (idx < 0) {
      _toast(folioTranslate('player.notInEpisodes'));
      return;
    }
    final next = idx + delta;
    if (next < 0 || next >= queue.length) {
      _toast(delta > 0 ? folioTranslate('player.lastVideo') : folioTranslate('player.firstVideo'));
      return;
    }
    final (seasonNumber, episode) = queue[next];
    await _playCatalogEpisode(seasonNumber, episode, pickFirstFile: true);
  }

  Future<void> _exitPlayer() async {
    if (_leaving) return;
    _leaving = true;
    try {
      await _player.pause();
    } catch (_) {}
    if (_PlayerPageState._openCount <= 1) {
      _stopOrientationFollow();
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      final deadline = DateTime.now().add(const Duration(milliseconds: 400));
      while (mounted &&
          MediaQuery.orientationOf(context) != Orientation.portrait &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
    }
    unawaited(_reportProgress(force: true));
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _useSubtitleData(String title, String data) async {
    await _player.setSubtitleTrack(SubtitleTrack.data(data, title: title));
    if (!mounted) return;
    _update(() {
      _externalSubtitles.add(title);
      _activeSubtitle = title;
    });
  }

  Future<void> _clearSubtitle() async {
    await _player.setSubtitleTrack(SubtitleTrack.no());
    if (!mounted) return;
    _update(() => _activeSubtitle = null);
  }

  String? _apiUrl(String path) {
    final base = widget.api.baseUrl?.replaceAll(RegExp(r'/+$'), '');
    if (base == null || base.isEmpty) return null;
    return '$base$path';
  }

  Future<void> _loadFolderSubtitles() async {
    if (_localPlayback) {
      await _loadLocalSubtitles();
      return;
    }
    final url = _apiUrl(ApiPath.libraryFiles.subtitles(_fileId));
    if (url == null) {
      _folderSubsReady = true;
      return;
    }
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 15),
        responseType: ResponseType.json,
        headers: {
          Headers.acceptHeader: 'application/json',
          ..._headers,
        },
      ),
    );
    try {
      final response = await dio.get<dynamic>(url);
      final body = response.data;
      if (body is! Map) return;
      final code = body['code'];
      final data = body['data'];
      if (code != 0 || data is! Map) return;
      final listed = ExternalSubtitleList.fromJson(Map<String, dynamic>.from(data));
      if (!mounted) return;
      _update(() {
        _subtitles
          ..clear()
          ..addAll(rankSubtitles(_fileName, listed.folder));
        _downloadedSubtitles
          ..clear()
          ..addAll(rankSubtitles(_fileName, listed.downloaded));
      });
      _folderSubsReady = true;
      await _maybeAutoSelectMatchedSubtitle();
    } catch (_) {
      // 列表失败时字幕菜单仍可「从手机选择」。
      _folderSubsReady = true;
    } finally {
      dio.close(force: true);
    }
  }

  Future<void> _maybeAutoSelectMatchedSubtitle() async {
    if (_didAutoPickSubtitle || !_playbackReady || !_folderSubsReady) return;
    if (_activeSubtitle != null) {
      _didAutoPickSubtitle = true;
      return;
    }
    SubtitleCandidate? match;
    for (final candidate in [..._subtitles, ..._downloadedSubtitles]) {
      if (candidate.recommended) {
        match = candidate;
        break;
      }
    }
    _didAutoPickSubtitle = true;
    if (match == null || !mounted) return;
    await _loadRemoteSubtitle(match, quiet: true);
  }

  Future<void> _loadLocalSubtitles() async {
    try {
      final item = await OfflineStore.load(_fileId);
      final names = item?.subtitles.map((sub) => sub.name).toList() ?? const <String>[];
      if (!mounted) return;
      _update(() {
        _subtitles
          ..clear()
          ..addAll(rankSubtitles(_fileName, names));
        _downloadedSubtitles.clear();
      });
      _folderSubsReady = true;
      await _maybeAutoSelectMatchedSubtitle();
    } catch (_) {
      _folderSubsReady = true;
    }
  }

  Future<void> _loadRemoteSubtitle(
    SubtitleCandidate candidate, {
    bool quiet = false,
  }) async {
    if (_localPlayback) {
      try {
        final file = await OfflineStore.subtitlePath(_fileId, candidate.name);
        if (file == null) {
          if (!quiet) _toast(folioTranslate('player.subtitleLoadFailed'));
          return;
        }
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) {
          if (!quiet) _toast(folioTranslate('player.noSubtitleContent'));
          return;
        }
        final data = Uint8List.fromList(bytes);
        if (looksBinary(data)) {
          if (!quiet) _toast(folioTranslate('player.subtitleNotText'));
          return;
        }
        await _useSubtitleData(candidate.name, decodeSubtitleBytes(data));
      } catch (_) {
        if (!quiet) _toast(folioTranslate('player.subtitleLoadFailed'));
      }
      return;
    }
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 20),
        responseType: ResponseType.bytes,
        headers: {..._headers},
      ),
    );
    try {
      final url = _apiUrl(ApiPath.libraryFiles.subtitleContent(_fileId));
      if (url == null) {
        if (!quiet) _toast(folioTranslate('player.subtitleLoadFailed'));
        return;
      }
      final response = await dio.get<List<int>>(
        url,
        queryParameters: {'name': candidate.name},
      );
      final raw = response.data;
      if (raw == null || raw.isEmpty) {
        if (!quiet) _toast(folioTranslate('player.noSubtitleContent'));
        return;
      }
      final bytes = Uint8List.fromList(raw);
      if (looksBinary(bytes)) {
        if (!quiet) _toast(folioTranslate('player.subtitleNotText'));
        return;
      }
      await _useSubtitleData(candidate.name, decodeSubtitleBytes(bytes));
    } catch (_) {
      if (!quiet) _toast(folioTranslate('player.subtitleLoadFailed'));
    } finally {
      dio.close(force: true);
    }
  }

  Future<void> _pickLocalSubtitle() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['srt', 'ass', 'ssa', 'vtt', 'sub', 'smi'],
    );
    if (file == null) return;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      _toast(folioTranslate('player.noSubtitleContent'));
      return;
    }
    if (looksBinary(bytes)) {
      _toast(folioTranslate('player.subtitleNotText'));
      return;
    }
    await _useSubtitleData(file.name, decodeSubtitleBytes(bytes));
  }

}
