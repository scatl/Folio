<script setup lang="ts">
import { onMounted, onUnmounted, ref, watch } from 'vue'

const props = withDefaults(
  defineProps<{
    active?: boolean
  }>(),
  { active: true },
)

const canvasRef = ref<HTMLCanvasElement | null>(null)

const FLOW_MS = 18000
const FLOW_STEPS = 56
const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)')

interface FlowPool {
  nx: number
  ny: number
  ax: number
  ay: number
  radiusFactor: number
  color: [number, number, number]
  alpha: number
  phase: number
}

const flowPools: FlowPool[] = [
  { nx: 0.12, ny: 0.18, ax: 0.16, ay: 0.1, radiusFactor: 0.58, color: [95, 179, 168], alpha: 0.55, phase: 0.2 },
  { nx: 0.88, ny: 0.78, ax: 0.14, ay: 0.12, radiusFactor: 0.64, color: [212, 165, 116], alpha: 0.5, phase: 1.7 },
  { nx: 0.48, ny: 0.42, ax: 0.18, ay: 0.14, radiusFactor: 0.46, color: [46, 111, 120], alpha: 0.42, phase: 3.1 },
  { nx: 0.22, ny: 0.86, ax: 0.12, ay: 0.08, radiusFactor: 0.4, color: [196, 137, 90], alpha: 0.36, phase: 4.4 },
  { nx: 0.72, ny: 0.16, ax: 0.1, ay: 0.11, radiusFactor: 0.34, color: [126, 90, 58], alpha: 0.28, phase: 5.2 },
]

let flowFrame = 0
let flowStart = 0
let frozenT: number | null = null

function paintFlow(ctx: CanvasRenderingContext2D, width: number, height: number, t: number) {
  const turn = t * Math.PI * 2
  ctx.clearRect(0, 0, width, height)
  ctx.save()
  ctx.filter = 'blur(36px)'
  for (const pool of flowPools) {
    const centerX = width * (pool.nx + pool.ax * Math.sin(turn + pool.phase))
    const centerY = height * (pool.ny + pool.ay * Math.cos(turn * 2 + pool.phase))
    const radius =
      Math.min(width, height) * pool.radiusFactor * (0.9 + 0.14 * Math.sin(turn * 2 + pool.phase))
    const [r, g, b] = pool.color
    const gradient = ctx.createRadialGradient(centerX, centerY, 0, centerX, centerY, radius * 1.35)
    gradient.addColorStop(0, `rgba(${r}, ${g}, ${b}, ${pool.alpha})`)
    gradient.addColorStop(0.55, `rgba(${r}, ${g}, ${b}, ${pool.alpha * 0.35})`)
    gradient.addColorStop(1, `rgba(${r}, ${g}, ${b}, 0)`)
    ctx.beginPath()
    for (let i = 0; i <= FLOW_STEPS; i++) {
      const angle = (i / FLOW_STEPS) * Math.PI * 2
      const wobble =
        1 +
        0.22 * Math.sin(angle * 3 + turn * 2 + pool.phase) +
        0.12 * Math.sin(angle * 5 - turn + pool.phase) +
        0.07 * Math.sin(angle * 2 + turn * 3)
      const x = centerX + Math.cos(angle) * radius * wobble
      const y = centerY + Math.sin(angle) * radius * wobble * 0.86
      if (i === 0) ctx.moveTo(x, y)
      else ctx.lineTo(x, y)
    }
    ctx.closePath()
    ctx.fillStyle = gradient
    ctx.fill()
  }
  ctx.restore()
}

function progressAt(now: number) {
  if (reduceMotion.matches) return 0.35
  if (frozenT != null) return frozenT
  if (flowStart === 0) return 0
  return ((now - flowStart) % FLOW_MS) / FLOW_MS
}

function drawFlow(now = performance.now()) {
  const canvas = canvasRef.value
  if (!canvas) return
  const width = canvas.clientWidth
  const height = canvas.clientHeight
  if (width < 1 || height < 1) return
  const dpr = Math.min(window.devicePixelRatio || 1, 2)
  const bitmapW = Math.round(width * dpr)
  const bitmapH = Math.round(height * dpr)
  if (canvas.width !== bitmapW || canvas.height !== bitmapH) {
    canvas.width = bitmapW
    canvas.height = bitmapH
  }
  const ctx = canvas.getContext('2d')
  if (!ctx) return
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
  paintFlow(ctx, width, height, progressAt(now))
}

function loopFlow(now: number) {
  if (flowStart === 0) flowStart = now
  drawFlow(now)
  if (!reduceMotion.matches && props.active) flowFrame = requestAnimationFrame(loopFlow)
}

function onResize() {
  drawFlow()
}

function startFlow() {
  cancelAnimationFrame(flowFrame)
  if (!props.active) return
  if (frozenT != null) {
    flowStart = performance.now() - frozenT * FLOW_MS
    frozenT = null
  }
  if (reduceMotion.matches) {
    drawFlow()
    return
  }
  flowFrame = requestAnimationFrame(loopFlow)
}

function stopFlow() {
  cancelAnimationFrame(flowFrame)
  flowFrame = 0
  if (!reduceMotion.matches && flowStart !== 0 && frozenT == null) {
    frozenT = ((performance.now() - flowStart) % FLOW_MS) / FLOW_MS
  }
}

onMounted(() => {
  startFlow()
  window.addEventListener('resize', onResize)
})

watch(
  () => props.active,
  (active) => {
    if (active) startFlow()
    else stopFlow()
  },
)

onUnmounted(() => {
  stopFlow()
  window.removeEventListener('resize', onResize)
})
</script>

<template>
  <canvas ref="canvasRef" class="folio-flow" aria-hidden="true" />
</template>

<style scoped>
.folio-flow {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  display: block;
  pointer-events: none;
}
</style>
