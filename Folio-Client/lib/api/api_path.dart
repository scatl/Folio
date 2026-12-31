abstract final class ApiPath {
  static const auth = _Auth();
  static const libraries = _Libraries();
  static const works = _Works();
  static const scrapeJobs = _ScrapeJobs();
  static const libraryFiles = _LibraryFiles();
  static const playback = _Playback();
  static const watchlist = _Watchlist();
  static const playlists = _Playlists();
  static const settings = _Settings();
  static const backup = _Backup();
  static const home = _Home();
  static const events = _Events();
  static const users = _Users();
  static const loginLogs = _LoginLogs();
  static const server = _Server();
  static const logs = _Logs();
  static const collections = _Collections();
  static const people = _People();
  static const opensubtitles = _OpenSubtitles();
}

class _Auth {
  const _Auth();
  static const _base = '/api/auth';

  final login = '$_base/login';
  final logout = '$_base/logout';
  final me = '$_base/me';
  final uiLocale = '$_base/ui-locale';
  final adultContent = '$_base/adult-content';
  final imageSizes = '$_base/image-sizes';
  final posters = '$_base/posters';
  final account = '$_base/account';
  final devices = '$_base/devices';
  final loginLogs = '$_base/login-logs';

  String device(int id) => '$devices/$id';
}

class _Libraries {
  const _Libraries();
  static const _base = '/api/libraries';

  final list = _base;
  final browse = '$_base/browse';
  final order = '$_base/order';

  String one(int id) => '$_base/$id';

  String scan(int id) => '$_base/$id/scan';

  String collections(int id) => '$_base/$id/collections';

  String collectionWorks(int id) => '$_base/$id/collections/works';
}

class _Works {
  const _Works();
  static const _base = '/api/works';

  final list = _base;

  final facets = '$_base/facets';

  final detail = '$_base/detail';

  String card(int id) => '$_base/$id/card';

  String one(int id) => '$_base/$id';

  String refresh(int id) => '$_base/$id/refresh';

  String collection(int id) => '$_base/$id/collection';

  String season(int id, int seasonNumber) => '$_base/$id/seasons/$seasonNumber';

  String episode(int id, int seasonNumber, int episodeNumber) =>
      '$_base/$id/seasons/$seasonNumber/episodes/$episodeNumber';
}

class _ScrapeJobs {
  const _ScrapeJobs();
  static const _base = '/api/scrape-jobs';

  final list = _base;
  final stats = '$_base/stats';

  String job(int id) => '$_base/$id';

  String retry(int id) => '$_base/$id/retry';
}

class _Settings {
  const _Settings();
  static const _base = '/api/settings';

  final root = _base;
  final setup = '$_base/setup';
  final tmdbImageSizes = '$_base/tmdb-image-sizes';
}

class _Backup {
  const _Backup();
  static const _base = '/api/backup';

  final export = '$_base/export';
  final upload = '$_base/upload';
  final verify = '$_base/verify';
  final restore = '$_base/restore';
}

class _Home {
  const _Home();

  final view = '/api/home';
}

class _Events {
  const _Events();

  final stream = '/api/events';
}

class _Users {
  const _Users();
  static const _base = '/api/users';

  final list = _base;

  String one(int id) => '$_base/$id';

  String devices(int id) => '$_base/$id/devices';

  String device(int userId, int deviceId) => '$_base/$userId/devices/$deviceId';

  String userLoginLogs(int id) => '$_base/$id/login-logs';
}

class _LoginLogs {
  const _LoginLogs();

  final list = '/api/login-logs';
}

class _Server {
  const _Server();
  static const _base = '/api/server';

  final identity = '$_base/identity';
  final connections = '$_base/connections';
  final resources = '$_base/resources';
  final remote = '$_base/remote';
}

class _Logs {
  const _Logs();
  static const _base = '/api/logs/server';

  final list = _base;
  final content = '$_base/content';
  final download = '$_base/download';
}

class _Collections {
  const _Collections();
  static const _base = '/api/collections';

  String one(String id) => '$_base/${Uri.encodeComponent(id)}';
}

class _People {
  const _People();
  static const _base = '/api/people';

  String one(String provider, String externalId) =>
      '$_base/${Uri.encodeComponent(provider)}/${Uri.encodeComponent(externalId)}';

  String refresh(String provider, String externalId) =>
      '${one(provider, externalId)}/refresh';
}

class _LibraryFiles {
  const _LibraryFiles();
  static const _base = '/api/library/files';

  final list = _base;

  String one(int id) => '$_base/$id';

  String content(int id) => '$_base/$id/content';

  String probe(int id) => '$_base/$id/probe';

  String subtitles(int id) => '$_base/$id/subtitles';

  String subtitleSearch(int id) => '$_base/$id/subtitles/search';

  String subtitleDownload(int id) => '$_base/$id/subtitles/download';

  String segments(int id) => '$_base/$id/segments';

  String subtitleContent(int id) => '$_base/$id/subtitles/content';

  String candidates(int id) => '$_base/$id/candidates';

  String match(int id) => '$_base/$id/match';
}

class _Playback {
  const _Playback();
  static const _base = '/api/playback';

  final progress = '$_base/progress';
  final continueWatching = '$_base/continue';
  final now = '$_base/now';

  String nowOne(String id) => '$_base/now/$id';

  String sessions(int fileId) => '$_base/sessions?fileId=$fileId';

  String sessionSeek(String id) => '$_base/sessions/$id/seek';

  String sessionHeartbeat(String id) => '$_base/sessions/$id/heartbeat';

  String session(String id) => '$_base/sessions/$id';

  String workProgress(int workId) => '$_base/progress/work/$workId';

  String workWatch(int workId) => '$_base/works/$workId';
}

class _Watchlist {
  const _Watchlist();
  static const _base = '/api/watchlist';

  final list = _base;

  String work(int workId) => '$_base/works/$workId';
}

class _Playlists {
  const _Playlists();
  static const _base = '/api/playlists';

  final list = _base;

  String one(int id) => '$_base/$id';

  String queue(int id) => '$_base/$id/queue';

  String items(int id) => '$_base/$id/items';

  String order(int id) => '$_base/$id/items/order';

  String item(int id, int workId) => '$_base/$id/items/$workId';
}

class _OpenSubtitles {
  const _OpenSubtitles();
  static const _base = '/api/opensubtitles';

  final login = '$_base/login';
  final session = '$_base/session';
}
