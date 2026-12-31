export { setUnauthorizedHandler } from './http'
export type { ListWorksParams } from './client/works'
export type { PlaybackClientCaps, PlaybackOpen } from './client/playback'
export type { BackupPreview } from './client/backup'

export {
  getEpisode,
  getSeason,
  getWork,
  getWorkByExternal,
  getWorkCard,
  listCollectionSiblings,
  listWorkFacets,
  listWorks,
  refreshWork,
} from './client/works'
export {
  browseDirectories,
  createLibrary,
  deleteLibrary,
  listCollectionWorks,
  listLibraries,
  listLibraryCollections,
  reorderLibraries,
  scanLibrary,
  updateLibrary,
} from './client/libraries'
export { getCollection } from './client/collections'
export { getPerson, refreshPerson } from './client/people'
export {
  confirmManualMatch,
  fetchEmbeddedSubtitle,
  fetchSubtitleBytes,
  getFile,
  getMediaSegments,
  listEmbeddedSubtitles,
  listReviewFiles,
  listSubtitles,
  downloadSubtitle,
  refreshFileMedia,
  searchMatchCandidates,
  searchSubtitles,
} from './client/library_files'
export {
  getOpenSubtitlesSession,
  loginOpenSubtitles,
  logoutOpenSubtitles,
} from './client/opensubtitles'
export {
  closePlaybackSession,
  getFilePlayback,
  getWorkPlayback,
  getWorkWatch,
  heartbeatPlaybackSession,
  listNowPlaying,
  openPlaybackSession,
  putPlaybackProgress,
  putWorkWatch,
  seekPlaybackSession,
  stopNowPlaying,
} from './client/playback'
export { getWatchlist, getWorkWanted, putWorkWanted } from './client/watchlist'
export {
  addPlaylistItem,
  createPlaylist,
  deletePlaylist,
  getPlaylist,
  getPlaylistQueue,
  listPlaylists,
  removePlaylistItem,
  renamePlaylist,
  reorderPlaylistItems,
} from './client/playlists'
export { deleteScrapeJob, getScrapeJobStats, listScrapeJobs, retryScrapeJob } from './client/scrape'
export { getHome } from './client/home'
export {
  getAuthMe,
  getLoginPosters,
  getUserImageSizes,
  listAllLoginLogs,
  listMyDevices,
  listMyLoginLogs,
  login,
  logout,
  revokeMyDevice,
  updateAccount,
  updateAdultContent,
  updateUiLocale,
  updateUserImageSizes,
} from './client/auth'
export {
  getServerConnections,
  getServerIdentity,
  getServerResources,
  updateServerRemote,
} from './client/server'
export { completeSetup, getSettings, getTmdbImageSizes, updateSettings } from './client/settings'
export { downloadServerLog, getServerLog, listServerLogs } from './client/logs'
export { downloadBackup, restoreBackup, uploadBackup, verifyBackup } from './client/backup'
export { createUser, deleteUser, listUsers, updateUser } from './client/users'
