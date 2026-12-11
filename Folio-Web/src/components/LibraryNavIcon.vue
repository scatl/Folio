<script setup lang="ts">
import type { LibraryIcon } from '../api/types'
import { normalizeLibraryIcon } from '../libraryIcons'

const props = defineProps<{
  icon?: LibraryIcon | string | null
}>()
</script>

<template>
  <svg v-if="normalizeLibraryIcon(props.icon) === 'series'" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <rect x="3" y="6" width="18" height="13" rx="2" stroke="currentColor" stroke-width="1.8" />
    <path d="M8 3l2.5 3M16 3l-2.5 3" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" />
    <path d="M8 12h8" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" />
  </svg>
  <svg v-else-if="normalizeLibraryIcon(props.icon) === 'folder'" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path
      d="M3 7.5A1.5 1.5 0 0 1 4.5 6H9l2 2h8.5A1.5 1.5 0 0 1 21 9.5v8A1.5 1.5 0 0 1 19.5 19h-15A1.5 1.5 0 0 1 3 17.5v-10Z"
      stroke="currentColor"
      stroke-width="1.8"
      stroke-linejoin="round"
    />
  </svg>
  <svg v-else-if="normalizeLibraryIcon(props.icon) === 'star'" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path
      d="M12 3.6l2.35 4.76 5.25.76-3.8 3.7.9 5.24L12 15.7l-4.7 2.46.9-5.24-3.8-3.7 5.25-.76L12 3.6z"
      stroke="currentColor"
      stroke-width="1.8"
      stroke-linejoin="round"
    />
  </svg>
  <svg v-else-if="normalizeLibraryIcon(props.icon) === 'disc'" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <circle cx="12" cy="12" r="8.2" stroke="currentColor" stroke-width="1.8" />
    <circle cx="12" cy="12" r="2.4" stroke="currentColor" stroke-width="1.8" />
  </svg>
  <svg v-else-if="normalizeLibraryIcon(props.icon) === 'play'" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <rect x="3.5" y="4.5" width="17" height="15" rx="3" stroke="currentColor" stroke-width="1.8" />
    <path d="M10 8.8v6.4l5.2-3.2L10 8.8z" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" />
  </svg>
  <svg v-else viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <rect x="3" y="5" width="18" height="14" rx="2" stroke="currentColor" stroke-width="1.8" />
    <path
      d="M8 5v14M16 5v14M3 10h18M3 14h18"
      stroke="currentColor"
      stroke-width="1.8"
      stroke-linecap="round"
    />
  </svg>
</template>
