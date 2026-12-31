import 'package:folio/api/entity/json_decode.dart';

class MediaTrack {
  const MediaTrack({
    this.codec,
    this.channels,
    this.language,
    this.bitrate,
    this.sampleRate,
    this.channelLayout,
    this.profile,
  });

  final String? codec;
  final int? channels;
  final String? language;
  final int? bitrate;
  final int? sampleRate;
  final String? channelLayout;
  final String? profile;

  factory MediaTrack.fromJson(Map<String, dynamic> json) {
    return MediaTrack(
      codec: json['codec']?.toString(),
      channels: asIntOrNull(json['channels']),
      language: json['language']?.toString(),
      bitrate: asIntOrNull(json['bitrate']),
      sampleRate: asIntOrNull(json['sampleRate']),
      channelLayout: json['channelLayout']?.toString(),
      profile: json['profile']?.toString(),
    );
  }
}

class ExternalSubtitleList {
  const ExternalSubtitleList({
    required this.folder,
    required this.downloaded,
  });

  final List<String> folder;
  final List<String> downloaded;

  factory ExternalSubtitleList.fromJson(Map<String, dynamic> json) {
    return ExternalSubtitleList(
      folder: jsonStringList(json['folder']),
      downloaded: jsonStringList(json['downloaded']),
    );
  }
}

class LibraryFileBrief {
  const LibraryFileBrief({
    required this.id,
    required this.fileName,
    required this.locator,
    this.parsedTitle,
    this.parsedYear,
    this.parsedSeason,
    this.parsedEpisode,
    this.fileSize,
    this.sourceModifiedAt,
    this.container,
    this.durationMs,
    this.videoCodec,
    this.videoWidth,
    this.videoHeight,
    this.videoFrameRate,
    this.videoBitrate,
    this.videoBitDepth,
    this.videoDynamicRange,
    this.videoProfile,
    this.videoPixelFormat,
    this.audioTracks = const [],
    this.subtitleTracks = const [],
  });

  final int id;
  final String fileName;
  final String locator;
  final String? parsedTitle;
  final int? parsedYear;
  final int? parsedSeason;
  final int? parsedEpisode;
  final int? fileSize;
  final String? sourceModifiedAt;
  final String? container;
  final int? durationMs;
  final String? videoCodec;
  final int? videoWidth;
  final int? videoHeight;
  final double? videoFrameRate;
  final int? videoBitrate;
  final int? videoBitDepth;
  final String? videoDynamicRange;
  final String? videoProfile;
  final String? videoPixelFormat;
  final List<MediaTrack> audioTracks;
  final List<MediaTrack> subtitleTracks;

  factory LibraryFileBrief.fromJson(Map<String, dynamic> json) {
    return LibraryFileBrief(
      id: asInt(json['id']),
      fileName: json['fileName']?.toString() ?? '',
      locator: json['locator']?.toString() ?? '',
      parsedTitle: json['parsedTitle']?.toString(),
      parsedYear: asIntOrNull(json['parsedYear']),
      parsedSeason: asIntOrNull(json['parsedSeason']),
      parsedEpisode: asIntOrNull(json['parsedEpisode']),
      fileSize: asIntOrNull(json['fileSize']),
      sourceModifiedAt: json['sourceModifiedAt']?.toString(),
      container: json['container']?.toString(),
      durationMs: asIntOrNull(json['durationMs']),
      videoCodec: json['videoCodec']?.toString(),
      videoWidth: asIntOrNull(json['videoWidth']),
      videoHeight: asIntOrNull(json['videoHeight']),
      videoFrameRate: asDouble(json['videoFrameRate']),
      videoBitrate: asIntOrNull(json['videoBitrate']),
      videoBitDepth: asIntOrNull(json['videoBitDepth']),
      videoDynamicRange: json['videoDynamicRange']?.toString(),
      videoProfile: json['videoProfile']?.toString(),
      videoPixelFormat: json['videoPixelFormat']?.toString(),
      audioTracks: jsonMaps(json['audioTracks'])
          .map(MediaTrack.fromJson)
          .toList(),
      subtitleTracks: jsonMaps(json['subtitleTracks'])
          .map(MediaTrack.fromJson)
          .toList(),
    );
  }
}
