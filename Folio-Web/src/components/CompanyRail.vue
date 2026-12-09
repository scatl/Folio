<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import type { CompanyView } from '../api/types'
import PosterMedia from './PosterMedia.vue'

const { t } = useI18n()

const props = defineProps<{
  items: CompanyView[]
  roleLabel: Record<string, string>
}>()

const railEl = ref<HTMLElement | null>(null)
const canScrollLeft = ref(false)
const canScrollRight = ref(false)
let resizeObserver: ResizeObserver | null = null

const showArrows = computed(() => canScrollLeft.value || canScrollRight.value)

function companyHref(company: CompanyView) {
  const id = company.externalId?.trim()
  if (!id) return null
  if (id.startsWith('http://') || id.startsWith('https://')) return id
  return `https://www.themoviedb.org/company/${encodeURIComponent(id)}`
}

function measureOverflow(el: HTMLElement) {
  const byScroll = el.scrollWidth - el.clientWidth
  if (byScroll > 2) return byScroll
  const style = getComputedStyle(el)
  const gap = Number.parseFloat(style.columnGap || style.gap || '0') || 0
  let total = 0
  const children = Array.from(el.children) as HTMLElement[]
  children.forEach((child, index) => {
    total += child.getBoundingClientRect().width
    if (index > 0) total += gap
  })
  return total - el.clientWidth
}

function updateScrollState() {
  const el = railEl.value
  if (!el) {
    canScrollLeft.value = false
    canScrollRight.value = false
    return
  }
  const max = Math.max(0, measureOverflow(el))
  canScrollLeft.value = el.scrollLeft > 2
  canScrollRight.value = max > 2 && el.scrollLeft < max - 2
}

async function refreshScrollState() {
  await nextTick()
  updateScrollState()
  requestAnimationFrame(() => {
    updateScrollState()
    window.setTimeout(updateScrollState, 120)
  })
}

function scrollByDir(dir: -1 | 1) {
  const el = railEl.value
  if (!el) return
  const step = Math.max(el.clientWidth * 0.75, 280)
  const max = Math.max(0, el.scrollWidth - el.clientWidth)
  const next = Math.min(max, Math.max(0, el.scrollLeft + dir * step))
  el.scrollTo({ left: next, behavior: 'smooth' })
  window.setTimeout(updateScrollState, 80)
  window.setTimeout(updateScrollState, 320)
}

watch(
  () => props.items.length,
  () => {
    void refreshScrollState()
  },
)

onMounted(async () => {
  window.addEventListener('resize', updateScrollState)
  await refreshScrollState()
  if (railEl.value && typeof ResizeObserver !== 'undefined') {
    resizeObserver = new ResizeObserver(() => updateScrollState())
    resizeObserver.observe(railEl.value)
  }
})

onUnmounted(() => {
  window.removeEventListener('resize', updateScrollState)
  resizeObserver?.disconnect()
  resizeObserver = null
})
</script>

<template>
  <section v-if="items.length" class="block">
    <div class="head">
      <h2>{{ t('rail.companies') }}</h2>
      <div v-if="showArrows" class="arrows">
        <button type="button" class="arrow" :aria-label="t('common.swipeLeft')" :disabled="!canScrollLeft" @click="scrollByDir(-1)">
          ‹
        </button>
        <button type="button" class="arrow" :aria-label="t('common.swipeRight')" :disabled="!canScrollRight" @click="scrollByDir(1)">
          ›
        </button>
      </div>
    </div>

    <div class="rail-shell">
      <div ref="railEl" class="rail" role="list" @scroll.passive="updateScrollState">
        <component
          :is="companyHref(company) ? 'a' : 'div'"
          v-for="company in items"
          :key="`${company.externalId}-${company.role}`"
          class="company-card"
          :class="{ clickable: !!companyHref(company) }"
          role="listitem"
          :href="companyHref(company) || undefined"
          :target="companyHref(company) ? '_blank' : undefined"
          :rel="companyHref(company) ? 'noreferrer' : undefined"
        >
          <div class="company-logo">
            <PosterMedia :src="company.logoUrl" :alt="company.name" fit="contain" size-kind="logo" />
          </div>
          <div class="company-meta">
            <strong>{{ company.name }}</strong>
            <small>
              {{ roleLabel[company.role] || company.role }}
              <template v-if="company.originCountry"> · {{ company.originCountry }}</template>
            </small>
          </div>
        </component>
      </div>
    </div>
  </section>
</template>

<style scoped>
.block {
  min-width: 0;
  max-width: 100%;
  width: 100%;
  overflow: hidden;
}

.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem;
  margin-bottom: 0.85rem;
}

.head h2 {
  margin: 0;
  font-family: var(--font-display);
  font-size: 0.95rem;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  color: var(--copper);
}

.arrows {
  display: inline-flex;
  gap: 0.35rem;
  flex-shrink: 0;
}

.arrow {
  width: 2rem;
  height: 2rem;
  border-radius: 999px;
  border: 1px solid var(--line-strong);
  background: rgba(255, 255, 255, 0.03);
  color: var(--ink);
  font-size: 1.25rem;
  line-height: 1;
  cursor: pointer;
  display: grid;
  place-items: center;
  transition:
    border-color 0.2s ease,
    background 0.2s ease,
    color 0.2s ease,
    opacity 0.2s ease;
}

.arrow:hover:not(:disabled) {
  border-color: rgba(212, 165, 116, 0.5);
  background: rgba(212, 165, 116, 0.12);
  color: var(--copper);
}

.arrow:disabled {
  opacity: 0.28;
  cursor: default;
}

.rail-shell {
  width: 100%;
  min-width: 0;
  max-width: 100%;
  overflow: hidden;
}

.rail {
  display: flex;
  gap: 0.65rem;
  width: 100%;
  min-width: 0;
  overflow-x: auto;
  overflow-y: hidden;
  overscroll-behavior-x: contain;
  -webkit-overflow-scrolling: touch;
  padding: 0.15rem 0;
  scroll-snap-type: x proximity;
  scrollbar-width: none;
  -ms-overflow-style: none;
}

.rail::-webkit-scrollbar {
  display: none;
  width: 0;
  height: 0;
}

.company-card {
  flex: 0 0 auto;
  box-sizing: border-box;
  width: 15rem;
  min-width: 0;
  scroll-snap-align: start;
  display: grid;
  grid-template-columns: 40px minmax(0, 1fr);
  gap: 0.65rem;
  align-items: center;
  padding: 0.5rem 0.75rem 0.5rem 0.5rem;
  border-radius: 12px;
  background: rgba(242, 239, 232, 0.04);
  border: 1px solid var(--line-strong);
  text-decoration: none;
  color: inherit;
  overflow: hidden;
}

.company-card.clickable {
  cursor: pointer;
  transition: border-color 0.2s ease;
}

.company-card.clickable:hover {
  border-color: rgba(212, 165, 116, 0.45);
}

.company-logo {
  width: 40px;
  height: 40px;
  overflow: hidden;
  border-radius: 8px;
  background: rgba(242, 239, 232, 0.04);
}

.company-logo :deep(.poster-media) {
  width: 100%;
  height: 100%;
  background: transparent;
}

.company-logo :deep(.poster-media-img) {
  padding: 0.3rem;
  box-sizing: border-box;
}

.company-logo :deep(.poster-mark) {
  width: 48%;
  min-width: 14px;
}

.company-meta {
  min-width: 0;
  overflow: hidden;
}

.company-meta strong {
  display: block;
  font-size: 0.88rem;
  color: var(--ink);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.company-meta small {
  display: block;
  color: var(--ink-faint);
  font-size: 0.75rem;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
