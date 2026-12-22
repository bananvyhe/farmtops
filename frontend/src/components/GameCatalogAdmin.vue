<script setup>
import { onBeforeUnmount, ref, watch } from "vue"
import { api } from "../api"

const query = ref("")
const search = ref("")
const withoutArticles = ref(false)
const page = ref(1)
const perPage = ref(25)
const sortBy = ref([{ key: "name", order: "asc" }])
const games = ref([])
const total = ref(0)
const loading = ref(false)
const error = ref("")
const preview = ref(null)
const dialog = ref(false)
const previewLoading = ref(false)
const confirmation = ref("")
const deleting = ref(false)
let debounce
let requestNumber = 0
let previewNumber = 0

const headers = [
  { title: "ID", key: "id" },
  { title: "Игра", key: "name" },
  { title: "Новости", key: "articles", sortable: false },
  { title: "Подписки", key: "bookmarks", sortable: false },
  { title: "Шарды", key: "shards", sortable: false },
  { title: "Профили", key: "profiles", sortable: false },
  { title: "Действия", key: "actions", sortable: false, align: "end" }
]
const labels = {
  articles: "Привязки новостей", bookmarks: "Подписки", shards: "Шарды", layers: "Слои",
  memberships: "Участники шардов", messages: "Сообщения шардов", profiles: "Профили источников",
  collection_runs: "Запуски сбора", observations: "Измерения", excerpts: "Отзывы",
  events: "События", snapshots: "Снимки", article_snapshots: "Снимки новостей",
  aliases: "Алиасы", steam_lookups: "Результаты поиска Steam"
}

watch(query, (value) => {
  clearTimeout(debounce)
  debounce = setTimeout(() => {
    page.value = 1
    search.value = (value || "").trim()
  }, 300)
})
async function loadGames() {
  const current = ++requestNumber
  loading.value = true
  error.value = ""
  try {
    const sort = sortBy.value[0] || { key: "name", order: "asc" }
    const result = await api.adminGames({
      q: search.value, page: page.value, per_page: perPage.value, sort: sort.key, order: sort.order,
      without_articles: withoutArticles.value
    })
    if (current !== requestNumber) return
    games.value = result.games
    total.value = result.total
    if (!result.games.length && page.value > 1) page.value--
  } catch (err) {
    if (current === requestNumber) error.value = err.message
  } finally {
    if (current === requestNumber) loading.value = false
  }
}
watch(withoutArticles, () => { page.value = 1 })
watch([page, perPage, sortBy, search, withoutArticles], loadGames, { immediate: true, deep: true })
onBeforeUnmount(() => { clearTimeout(debounce); requestNumber++; previewNumber++ })

async function openPreview(game) {
  const current = ++previewNumber
  preview.value = null
  confirmation.value = ""
  error.value = ""
  dialog.value = true
  previewLoading.value = true
  try {
    const result = await api.adminGame(game.id)
    if (current === previewNumber) preview.value = result
  } catch (err) {
    if (current === previewNumber) { error.value = err.message; dialog.value = false }
  } finally {
    if (current === previewNumber) previewLoading.value = false
  }
}
async function removeGame() {
  if (!preview.value || confirmation.value !== preview.value.game.name || deleting.value) return
  deleting.value = true
  try {
    await api.deleteAdminGame(preview.value.game.id, confirmation.value)
    dialog.value = false
    preview.value = null
    await loadGames()
  } catch (err) { error.value = err.message }
  finally { deleting.value = false }
}
</script>

<template>
  <section class="card card--dark card-wide game-catalog">
    <h2>Игры в базе</h2>
    <v-text-field v-model="query" label="Поиск по названию или slug" clearable density="compact"
      variant="outlined" hide-details class="catalog-search" />
    <v-checkbox v-model="withoutArticles" label="Только игры без новостей" density="compact" hide-details />
    <v-alert v-if="error && !dialog" type="error" class="mb-3">{{ error }}</v-alert>
    <v-data-table-server v-model:page="page" v-model:items-per-page="perPage" v-model:sort-by="sortBy"
      :headers="headers" :items="games" :items-length="total" :loading="loading"
      :items-per-page-options="[25, 50, 100]" item-value="id" density="comfortable"
      no-data-text="Игры не найдены">
      <template #item.name="{ item }">
        <div>{{ item.name }}</div>
        <small class="catalog-slug">{{ item.slug }}</small>
      </template>
      <template #item.actions="{ item }">
        <v-btn color="error" variant="tonal" size="small" @click="openPreview(item)">Удалить</v-btn>
      </template>
    </v-data-table-server>
    <v-dialog v-model="dialog" :persistent="deleting" max-width="720">
      <v-card>
        <v-card-title>Удаление игры<span v-if="preview"> · {{ preview.game.name }}</span></v-card-title>
        <v-card-text>
          <v-progress-linear v-if="previewLoading" indeterminate />
          <template v-if="preview">
            <p class="mb-3">Новости сохранятся. Привязки, подписки, статистика и данные шардов будут удалены безвозвратно.</p>
            <v-table density="compact">
              <tbody><tr v-for="(count, key) in preview.impact" :key="key">
                <td>{{ labels[key] }}</td><td class="text-right">{{ count }}</td>
              </tr></tbody>
            </v-table>
            <div v-if="preview.articles.length" class="mt-4">
              <strong>Последние связанные новости</strong>
              <ul><li v-for="article in preview.articles" :key="article.id">
                <RouterLink :to="'/news/' + article.id" target="_blank">{{ article.title || '#' + article.id }}</RouterLink>
              </li></ul>
            </div>
            <v-text-field v-model="confirmation" label="Введите точное название игры" variant="outlined"
              hide-details class="mt-4" autocomplete="off" />
            <v-alert v-if="error" type="error" class="mt-3">{{ error }}</v-alert>
          </template>
        </v-card-text>
        <v-card-actions>
          <v-spacer />
          <v-btn :disabled="deleting" @click="dialog = false">Отмена</v-btn>
          <v-btn color="error" :loading="deleting" :disabled="!preview || confirmation !== preview.game.name"
            @click="removeGame">Удалить игру</v-btn>
        </v-card-actions>
      </v-card>
    </v-dialog>
  </section>
</template>

<style scoped>
.game-catalog { display: grid; gap: 1rem; }
.catalog-search { max-width: 32rem; }
.catalog-slug { opacity: 0.7; overflow-wrap: anywhere; }
</style>
