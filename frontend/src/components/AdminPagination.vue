<script setup>
defineProps({ total: { type: Number, required: true } })
const page = defineModel("page", { type: Number, default: 1 })
const size = defineModel("size", { type: Number, default: 25 })
</script>

<template>
  <div v-if="total > 0" class="admin-pagination">
    <v-select v-model="size" :items="[10, 25, 50, 100]" label="На странице"
      density="compact" variant="outlined" hide-details @update:model-value="page = 1" />
    <span>{{ total }} записей</span>
    <v-pagination v-if="total > size" v-model="page" :length="Math.ceil(total / size)"
      :total-visible="5" density="comfortable" />
  </div>
</template>

<style scoped>
.admin-pagination { display: flex; align-items: center; flex-wrap: wrap; gap: .75rem; margin-block: .75rem; }
.admin-pagination :deep(.v-select) { max-width: 10rem; }
</style>
