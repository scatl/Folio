<script setup lang="ts">
withDefaults(
  defineProps<{
    modelValue?: string
    value: string
    name?: string
    disabled?: boolean
  }>(),
  {
    modelValue: '',
    name: undefined,
    disabled: false,
  },
)

const emit = defineEmits<{
  'update:modelValue': [value: string]
}>()

function onChange(event: Event) {
  const input = event.target as HTMLInputElement
  if (input.checked) emit('update:modelValue', input.value)
}
</script>

<template>
  <span class="folio-radio" :class="{ on: modelValue === value, disabled }">
    <input
      type="radio"
      :name="name"
      :value="value"
      :checked="modelValue === value"
      :disabled="disabled"
      @change="onChange"
    />
    <span class="dot" aria-hidden="true" />
  </span>
</template>

<style scoped>
.folio-radio {
  position: relative;
  width: 20px;
  height: 20px;
  flex: none;
  display: grid;
  place-items: center;
  border: 1.5px solid var(--line-strong);
  border-radius: 999px;
  background: transparent;
  transform: scale(0.86);
  transition:
    background 220ms cubic-bezier(0.34, 1.56, 0.64, 1),
    border-color 220ms cubic-bezier(0.34, 1.56, 0.64, 1),
    transform 220ms cubic-bezier(0.34, 1.56, 0.64, 1);
}

.folio-radio.on {
  border-color: var(--copper, #d4a574);
  transform: scale(1);
}

.folio-radio.disabled {
  opacity: 0.45;
}

.folio-radio input {
  position: absolute;
  inset: 0;
  margin: 0;
  opacity: 0;
  cursor: pointer;
}

.folio-radio input:disabled {
  cursor: default;
}

.folio-radio:has(input:focus-visible) {
  box-shadow: 0 0 0 3px var(--copper-soft, rgba(212, 165, 116, 0.28));
}

.folio-radio .dot {
  width: 8px;
  height: 8px;
  border-radius: 999px;
  background: var(--copper, #d4a574);
  transform: scale(0);
  transition: transform 220ms cubic-bezier(0.34, 1.56, 0.64, 1);
}

.folio-radio.on .dot {
  transform: scale(1);
}
</style>
