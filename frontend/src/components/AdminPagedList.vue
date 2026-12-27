<script setup>
import { computed, ref, watch } from "vue"
import AdminPagination from "./AdminPagination.vue"

const props = defineProps({
  items: { type: Array, default: () => [] },
  itemKey: { type: String, default: "id" },
  searchKeys: { type: Array, default: () => [] }
})
const page = ref(1)
const size = ref(25)
const query = ref("")
const filtered = computed(() => {
  const term = (query.value || "").trim().toLocaleLowerCase()
  return term ? props.items.filter(item => props.searchKeys.some(key =>
    String(item[key] ?? "").toLocaleLowerCase().includes(term))) : props.items
})
const visible = computed(() => filtered.value.slice((page.value - 1) * size.value, page.value * size.value))
watch(query, () => { page.value = 1 })
watch([() => filtered.value.length, size], () => {
  page.value = Math.min(page.value, Math.max(1, Math.ceil(filtered.value.length / size.value)))
})
</script>

<template>
  <div class="admin-paged-list">
    <v-text-field v-if="searchKeys.length && items.length > 10" v-model="query" label="Поиск в списке"
      clearable density="compact" variant="outlined" hide-details class="list-search" />
    <v-table v-if="visible.length" density="comfortable">
      <tbody>
        <tr v-for="item in visible" :key="item[itemKey]">
          <td class="list-cell"><slot :item="item" /></td>
        </tr>
      </tbody>
    </v-table>
    <p v-else class="text-medium-emphasis">Нет записей.</p>
    <AdminPagination v-model:page="page" v-model:size="size" :total="filtered.length" />
  </div>
</template>

<style scoped>
.list-search { max-width: 28rem; margin-block: .75rem; }
.list-cell { padding-block: .5rem !important; height: auto !important; overflow-wrap: anywhere; }
</style>
