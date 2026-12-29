part of '../player_page.dart';

extension _PlayerQualitySheet on _PlayerPageState {
  String _qualityLabel(String id) {
    return switch (id) {
      'auto' => folioTranslate('player.qualityAuto'),
      '2160p-20' => folioTranslate('player.quality2160'),
      '1080p-8' => folioTranslate('player.quality1080'),
      '720p-4' => folioTranslate('player.quality720'),
      '480p-1.5' => folioTranslate('player.quality480'),
      _ => folioTranslate('player.qualityOriginal'),
    };
  }

  Future<void> _applyPlaybackQuality(String id) async {
    if (id == _playbackQuality) return;
    await writePlaybackQuality(id);
    if (!mounted) return;
    _playbackQuality = id;
    _pendingResume = _position > Duration.zero ? _position : _pendingResume;
    _prepareFade.value = 1;
    _update(() {
      _preparing = true;
      _prepareError = null;
    });
    await _prepareAndOpen();
  }

  Widget _buildQualityPanel() {
    final options = offeredPlaybackQualities(_sourceHeight);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final id in options)
          _settingsTile(
            title: _qualityLabel(id),
            selected: id == _playbackQuality || (_playbackQuality == 'default' && id == 'original'),
            autofocus: id == _playbackQuality || (_playbackQuality == 'default' && id == 'original'),
            onTap: () => _applyPlaybackQuality(id),
          ),
      ],
    );
  }

  Future<void> _showPlaybackQuality() async {
    if (_embedSettingsInSidePanel) {
      _openSidePanelPage(_SplitKind.quality);
      return;
    }
    final options = offeredPlaybackQualities(_sourceHeight);
    final selected = await _showSheet<String>(
      (context) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Text(folioTranslate('player.quality'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          for (final id in options)
            _settingsTile(
              title: _qualityLabel(id),
              selected: id == _playbackQuality || (_playbackQuality == 'default' && id == 'original'),
              onTap: () => Navigator.pop(context, id),
            ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    await _applyPlaybackQuality(selected);
  }
}
