<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { shouldBlurAdult } from '../lib/adultContent'
import { displayImageUrl, type ImageSizeKind } from '../lib/imageSource'

const props = withDefaults(
  defineProps<{
    src?: string | null
    alt?: string
    loading?: 'lazy' | 'eager'
    /** cover：海报裁切；contain：横图 / logo 完整显示 */
    fit?: 'cover' | 'contain'
    /** 套用哪档本地尺寸偏好 */
    sizeKind?: ImageSizeKind
    /** 成人标记；账号设为 blur 时自动模糊 */
    adult?: boolean | null
  }>(),
  {
    src: null,
    alt: '',
    loading: 'lazy',
    fit: 'cover',
    sizeKind: 'poster',
    adult: null,
  },
)

const blurred = computed(() => shouldBlurAdult(props.adult))

const failed = ref(false)
const ready = ref(false)

const resolvedSrc = computed(() => displayImageUrl(props.src, props.sizeKind) ?? null)

watch(resolvedSrc, () => {
  failed.value = false
  ready.value = false
})

const hasSrc = computed(() => !!resolvedSrc.value?.trim())
const showPlaceholder = computed(() => !hasSrc.value || failed.value || !ready.value)

function onLoad() {
  ready.value = true
}

function onError() {
  failed.value = true
  ready.value = false
}

/** 缓存命中时可能不触发 load，需同步一次。 */
function bindImg(el: unknown) {
  const img = el as HTMLImageElement | null
  if (!img || failed.value) return
  if (img.complete && img.naturalWidth > 0) {
    ready.value = true
  } else if (img.complete && img.naturalWidth === 0) {
    failed.value = true
  }
}
</script>

<template>
  <div class="poster-media" :class="{ blurred }">
    <div v-if="showPlaceholder" class="poster-placeholder" aria-hidden="true">
      <img class="poster-mark" src="/folio-mark.svg" alt="" />
    </div>
    <img
      v-if="hasSrc && !failed"
      :ref="bindImg"
      class="poster-media-img"
      :class="[fit === 'contain' ? 'fit-contain' : 'fit-cover', { 'is-ready': ready }]"
      :src="resolvedSrc!"
      :alt="alt"
      :loading="loading"
      @load="onLoad"
      @error="onError"
    />
  </div>
</template>

<style scoped>
.poster-media {
  position: relative;
  display: block;
  width: 100%;
  height: 100%;
  min-height: 0;
  overflow: hidden;
  background: var(--bg-soft);
}

.poster-media-img,
.poster-placeholder {
  width: 100%;
  height: 100%;
  display: block;
}

.poster-placeholder {
  position: absolute;
  inset: 0;
  z-index: 0;
  display: grid;
  place-items: center;
  /* Match Folio-Client PosterImage.placeholder: opaque soft wash, no translucent band. */
  background: linear-gradient(135deg, #1a2422, var(--bg-soft), #221e1a);
}

.poster-media-img {
  position: absolute;
  inset: 0;
  z-index: 1;
  opacity: 0;
  transition: opacity 0.18s ease;
}

.poster-media-img.is-ready {
  opacity: 1;
}

.poster-media-img.fit-cover {
  object-fit: cover;
}

.poster-media-img.fit-contain {
  object-fit: contain;
}

.poster-media.blurred .poster-media-img {
  filter: blur(18px);
  transform: scale(1.08);
}

.poster-mark {
  width: 36%;
  min-width: 22px;
  height: auto;
  pointer-events: none;
}

@media (prefers-reduced-motion: reduce) {
  .poster-media-img {
    transition: none;
  }
}
</style>
