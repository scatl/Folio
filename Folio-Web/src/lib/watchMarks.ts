import { reactive, ref } from 'vue'

export const watchMarks = reactive<Record<number, string>>({})

export function noteWatch(workId: number, watchState: string) {
  watchMarks[workId] = watchState
}

/** Bumped when the watchlist changes so home can reload. */
export const watchlistTick = ref(0)

export function noteWatchlist() {
  watchlistTick.value += 1
}

/** Bumped when playlists change so home can reload. */
export const playlistTick = ref(0)

export function notePlaylist() {
  playlistTick.value += 1
}
