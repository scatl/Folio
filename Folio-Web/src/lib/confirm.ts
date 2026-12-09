import { reactive } from 'vue'
import { t } from '../i18n'

export type ConfirmOptions = {
  title?: string
  message: string
  confirmLabel?: string
  cancelLabel?: string
  danger?: boolean
}

type ConfirmState = {
  open: boolean
  title: string
  message: string
  confirmLabel: string
  cancelLabel: string
  danger: boolean
}

type Resolver = (value: boolean) => void

const state = reactive<ConfirmState>({
  open: false,
  title: '',
  message: '',
  confirmLabel: '',
  cancelLabel: '',
  danger: false,
})

let resolveCurrent: Resolver | null = null

function close(result: boolean) {
  if (!state.open) return
  state.open = false
  const resolve = resolveCurrent
  resolveCurrent = null
  resolve?.(result)
}

export function confirmDialog(options: ConfirmOptions | string): Promise<boolean> {
  if (resolveCurrent) close(false)
  const opts = typeof options === 'string' ? { message: options } : options
  state.title = opts.title?.trim() || t('common.pleaseConfirm')
  state.message = opts.message
  state.confirmLabel = opts.confirmLabel?.trim() || t('common.confirm')
  state.cancelLabel = opts.cancelLabel?.trim() || t('common.cancel')
  state.danger = !!opts.danger
  state.open = true
  return new Promise<boolean>((resolve) => {
    resolveCurrent = resolve
  })
}

export function useConfirmDialog() {
  return {
    state,
    accept: () => close(true),
    cancel: () => close(false),
  }
}
