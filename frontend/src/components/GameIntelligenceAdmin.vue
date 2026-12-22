<script setup>
import { onMounted, reactive, ref } from "vue"
import { api } from "../api"

const data = ref({ sources: [], profiles: [], runs: [], reviews: [], aliases: [], steam_lookups: [] })
const error = ref("")
const query = ref("")
const games = ref([])
const gameId = ref("")
const source = reactive({ key: "steam", name: "", enabled: false })
const profile = reactive({ source_id: "", external_id: "", feed_url: "" })
const alias = ref("")
const deleteQuery = ref("")
const deleteGames = ref([])
const deletePage = ref(1)
const deleteHasMore = ref(false)
const deletePreview = ref(null)
const deleteConfirmation = ref("")
const deleting = ref(false)
const impactLabels = {
  articles: "Привязки новостей", bookmarks: "Подписки", shards: "Шарды", layers: "Слои",
  memberships: "Участники шардов", messages: "Сообщения шардов", profiles: "Профили источников",
  collection_runs: "Запуски сбора", observations: "Измерения", excerpts: "Отзывы",
  events: "События", snapshots: "Снимки", article_snapshots: "Снимки новостей",
  aliases: "Алиасы", steam_lookups: "Результаты поиска Steam"
}

async function findDeleteGames(page = 1) {
  error.value = ""
  deletePreview.value = null
  deleteConfirmation.value = ""
  try {
    const result = await api.adminGames({ q: deleteQuery.value, page })
    deleteGames.value = result.games
    deletePage.value = page
    deleteHasMore.value = result.has_more
  } catch (err) { error.value = err.message }
}
async function previewDelete(id) {
  error.value = ""
  deleteConfirmation.value = ""
  deletePreview.value = null
  try { deletePreview.value = await api.adminGame(id) }
  catch (err) { error.value = err.message }
}
async function deleteGame() {
  if (!deletePreview.value || deleteConfirmation.value !== deletePreview.value.game.name || deleting.value) return
  deleting.value = true
  error.value = ""
  try {
    await api.deleteAdminGame(deletePreview.value.game.id, deleteConfirmation.value)
    await findDeleteGames(deletePage.value)
    await load()
  } catch (err) { error.value = err.message }
  finally { deleting.value = false }
}

async function load() {
  try { data.value = await api.adminGameIntelligence() }
  catch (err) { error.value = err.message }
}
async function search() {
  try { games.value = (await api.searchGames({ q: query.value })).games }
  catch (err) { error.value = err.message }
}
async function save(path, payload, method = "POST") {
  error.value = ""
  try {
    await api.saveGameIntelligence(path, payload, method)
    await load()
  } catch (err) { error.value = err.message }
}
function editSource(item) { Object.assign(source, item) }
function editProfile(item) {
  Object.assign(profile, { id: item.id, source_id: item.source_id, external_id: item.external_id, feed_url: item.feed_url || "" })
  gameId.value = item.game_id
  games.value = [{ id: item.game_id, name: item.game }]
}
function resetForms() {
  Object.assign(source, { id: undefined, key: "steam", name: "", enabled: false })
  Object.assign(profile, { id: undefined, source_id: "", external_id: "", feed_url: "" })
}
onMounted(load)
</script>

<template>
  <section class="card card--dark">
    <h2>Game Intelligence</h2>
    <p v-if="error" class="error">{{ error }}</p>
    <h3>Удаление ошибочной игры</h3>
    <form @submit.prevent="findDeleteGames()">
      <input v-model="deleteQuery" placeholder="Название игры">
      <button>Найти игры</button>
    </form>
    <ul><li v-for="game in deleteGames" :key="game.id">
      {{ game.name }} (#{{ game.id }})
      <button @click="previewDelete(game.id)">Проверить связи</button>
    </li></ul>
    <button v-if="deletePage > 1" @click="findDeleteGames(deletePage - 1)">Назад</button>
    <button v-if="deleteHasMore" @click="findDeleteGames(deletePage + 1)">Далее</button>
    <div v-if="deletePreview">
      <h4>{{ deletePreview.game.name }} (#{{ deletePreview.game.id }})</h4>
      <p>Новости сохранятся. Привязки будут удалены, автоматическое распознавание для этих новостей будет остановлено. Шарды, их участники и сообщения будут удалены безвозвратно.</p>
      <ul><li v-for="(count, key) in deletePreview.impact" :key="key">{{ impactLabels[key] }} · {{ count }}</li></ul>
      <ul v-if="deletePreview.articles.length">
        <li v-for="article in deletePreview.articles" :key="article.id">
          <RouterLink :to="'/news/' + article.id">{{ article.title || '#' + article.id }}</RouterLink>
        </li>
      </ul>
      <form @submit.prevent="deleteGame">
        <input v-model="deleteConfirmation" placeholder="Введите точное название игры" autocomplete="off">
        <button :disabled="deleting || deleteConfirmation !== deletePreview.game.name">Удалить игру и связанные данные</button>
        <button type="button" @click="deletePreview = null; deleteConfirmation = ''">Отмена</button>
      </form>
    </div>
    <h3>Источники</h3>
    <ul>
      <li v-for="item in data.sources" :key="item.id">
        {{ item.name }} · {{ item.key }} · {{ item.enabled ? "включён" : "выключен" }}
        <button @click="editSource(item)">Изменить</button>
      </li>
    </ul>
    <form @submit.prevent="save('source', source)">
      <select v-model="source.key"><option value="steam">Steam</option><option value="rss">RSS/Atom</option></select>
      <input v-model="source.name" placeholder="Название" required>
      <label><input v-model="source.enabled" type="checkbox"> Включён</label>
      <button>Сохранить источник</button>
      <button type="button" @click="resetForms">Новая запись</button>
    </form>
    <h3>Выбор игры</h3>
    <form @submit.prevent="search">
      <input v-model="query" placeholder="Название игры">
      <button>Найти</button>
    </form>
    <select v-model="gameId">
      <option value="">Выберите игру</option>
      <option v-for="game in games" :key="game.id" :value="game.id">{{ game.name }}</option>
    </select>
    <h3>Профили источников</h3>
    <form @submit.prevent="save('profile', { ...profile, game_id: gameId })">
      <select v-model="profile.source_id" required>
        <option value="">Источник</option>
        <option v-for="item in data.sources" :key="item.id" :value="item.id">{{ item.name }}</option>
      </select>
      <input v-model="profile.external_id" placeholder="Внешний ID" required>
      <input v-model="profile.feed_url" placeholder="URL RSS/Atom">
      <button :disabled="!gameId">Сохранить профиль</button>
      <button type="button" @click="resetForms">Новый профиль</button>
    </form>
    <ul>
      <li v-for="item in data.profiles" :key="item.id">
        {{ item.game }} · {{ item.source }} / {{ item.external_id }} · {{ item.observations }} измерений, {{ item.events }} событий
        <button @click="editProfile(item)">Изменить</button>
        <button @click="save('profile/' + item.id, {}, 'DELETE')">Удалить</button>
      </li>
    </ul>
    <h3>Алиасы выбранной игры</h3>
    <form @submit.prevent="save('alias', { game_id: gameId, name: alias })">
      <input v-model="alias" placeholder="Алиас" required>
      <button :disabled="!gameId">Добавить</button>
    </form>
    <ul><li v-for="item in data.aliases" :key="item.id">{{ item.game }} · {{ item.name }}
      <button @click="save('alias/' + item.id, {}, 'DELETE')">Удалить</button>
    </li></ul>
    <h3>Ручная проверка</h3>
    <p v-if="!data.reviews.length">Нет ожидающих проверок.</p>
    <div v-for="review in data.reviews" :key="review.id">
      <RouterLink :to="'/news/' + review.article_id">{{ review.title }}</RouterLink>
      <span v-if="review.recognized_name"> · Распознано: {{ review.recognized_name }}</span>
      <span v-if="review.recognition_error" class="error"> · {{ review.recognition_error }}</span>
      <button v-if="!review.ambiguous" @click="save('recognize/' + review.id)">Отправить на распознавание</button>
      <button v-for="candidate in review.candidates" :key="candidate.game_id"
        @click="save('review/' + review.id, { game_id: candidate.game_id })">
        {{ candidate.name }} ({{ candidate.score }})
      </button>
      <button :disabled="!gameId" @click="save('review/' + review.id, { game_id: gameId })">Выбрать найденную игру</button>
      <button @click="save('review/' + review.id, {}, 'DELETE')">Отклонить</button>
    </div>
    <h3>Последние запуски</h3>
    <ul><li v-for="run in data.runs" :key="run.id">
      #{{ run.id }} · {{ run.collector }} · {{ run.status }} {{ run.error }}
      <button v-if="run.status === 'failed'" @click="save('run/' + run.id)">Повторить</button>
    </li></ul>
    <h3>Поиск Steam требует проверки</h3>
    <ul><li v-for="item in data.steam_lookups" :key="item.game_id">
      {{ item.game }} · {{ item.status }} {{ item.error }}
      <span v-for="candidate in item.candidates" :key="candidate.id"> · {{ candidate.name }} ({{ candidate.id }})</span>
    </li></ul>
  </section>
</template>
