import { ApiPath } from '../api/path'

const QUALITY_KEY = 'folio.player.quality'

export const QUALITY_IDS = ['original', 'auto', '2160p-20', '1080p-8', '720p-4', '480p-1.5'] as const

export function readStoredQuality(): string {
  try {
    const raw = localStorage.getItem(QUALITY_KEY)
    if (raw && (QUALITY_IDS as readonly string[]).includes(raw)) return raw
  } catch {
    // Private mode keeps the default.
  }
  return 'default'
}

export function writeStoredQuality(quality: string) {
  try {
    localStorage.setItem(QUALITY_KEY, quality)
  } catch {
    // Ignore.
  }
}

export function playbackNetwork(): 'local' | 'remote' {
  const host = window.location.hostname
  if (host === 'localhost' || host === '127.0.0.1' || host === '::1' || host.endsWith('.local')) return 'local'
  if (/^10\./.test(host) || /^192\.168\./.test(host) || /^172\.(1[6-9]|2\d|3[0-1])\./.test(host)) return 'local'
  return 'remote'
}

export function offeredQualities(sourceHeight: number | null | undefined): string[] {
  const tiers = [
    ['2160p-20', 2160],
    ['1080p-8', 1080],
    ['720p-4', 720],
    ['480p-1.5', 480],
  ] as const
  const visible = tiers.filter((item) => sourceHeight == null || sourceHeight <= 0 || item[1] <= sourceHeight).map((item) => item[0])
  return ['original', 'auto', ...visible]
}

function hlsCanPlay(video: HTMLVideoElement, contentType: string) {
  const nativeHls = video.canPlayType('application/vnd.apple.mpegurl') !== ''
  if (nativeHls && video.canPlayType(contentType) === 'probably') return true
  return typeof MediaSource !== 'undefined' && MediaSource.isTypeSupported(contentType)
}

export function webPlaybackCaps() {
  const video = document.createElement('video')
  const probably = (type: string) => video.canPlayType(type) === 'probably'
  const videoCodecs = ['h264']
  if (
    hlsCanPlay(video, 'video/mp4; codecs="hvc1.2.4.L153.B0"')
    || hlsCanPlay(video, 'video/mp4; codecs="hev1.2.4.L153.B0"')
  ) {
    videoCodecs.push('hevc')
  }
  if (hlsCanPlay(video, 'video/mp4; codecs="av01.0.05M.08"')) videoCodecs.push('av1')
  if (hlsCanPlay(video, 'video/webm; codecs="vp9"') || hlsCanPlay(video, 'video/webm; codecs="vp09.00.10.08"')) {
    videoCodecs.push('vp9')
  }
  const audioCodecs = ['aac']
  if (probably('audio/mpeg')) audioCodecs.push('mp3')
  if (probably('audio/webm; codecs="opus"') || probably('audio/ogg; codecs="opus"')) audioCodecs.push('opus')
  return {
    directContainers: ['mp4', 'm4v', 'webm'],
    videoCodecs,
    audioCodecs,
    maxAudioChannels: 2,
  }
}

export async function webHdrSupport(): Promise<boolean> {
  const caps = navigator.mediaCapabilities
  if (!caps?.decodingInfo) return false
  try {
    const info = await caps.decodingInfo({
      type: 'file',
      video: {
        contentType: 'video/mp4; codecs="hvc1.2.4.L153.B0"',
        width: 3840,
        height: 2160,
        bitrate: 20_000_000,
        framerate: 24,
        hdrMetadataType: 'smpteSt2086',
        colorGamut: 'p3',
        transferFunction: 'pq',
      },
    })
    return info.supported
  } catch {
    return false
  }
}

export async function measureBandwidth(fileId: number): Promise<number | null> {
  const started = performance.now()
  try {
    const res = await fetch(ApiPath.libraryFiles.content(fileId), {
      credentials: 'include',
      headers: { Range: 'bytes=0-1048575' },
    })
    if (!res.ok && res.status !== 206) return null
    const bytes = await res.arrayBuffer()
    const seconds = (performance.now() - started) / 1000
    if (bytes.byteLength < 64 * 1024 || seconds <= 0) return null
    return Math.round((bytes.byteLength * 8) / seconds)
  } catch {
    return null
  }
}
