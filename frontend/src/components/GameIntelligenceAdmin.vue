<script setup>
import { onMounted, reactive, ref } from "vue"
import { api } from "../api"

const data = ref({ sources: [], profiles: [], runs: [], reviews: [], aliases: [], steam_lookups: [] })
const error = ref("")
const notice = ref("")
const selecting = ref(null)
const selectedArticles = reactive({})
const query = ref("")
const games = ref([])
const gameId = ref("")
const source = reactive({ key: "steam", name: "", enabled: false })
const profile = reactive({ source_id: "", external_id: "", feed_url: "" })
const alias = ref("")

async function load() {
  try {
    data.value = await api.adminGameIntelligence()
    for (const item of data.value.steam_lookups) {
      if (selectedArticles[item.game_id] == null) selectedArticles[item.game_id] = item.articles?.[0]?.id || ""
    }
  }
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
async function selectCandidate(item, candidate) {
  error.value = ""
  notice.value = ""
  selecting.value = item.game_id
  try {
    const result = await api.saveGameIntelligence(`steam_candidate/${item.game_id}`, {
      app_id: candidate.id, article_id: selectedArticles[item.game_id] || undefined
    })
    notice.value = result.queued ? "Профиль сохранён. Сбор для выбранной новости поставлен в очередь." : "Профиль сохранён. Связанных новостей нет."
    await load()
  } catch (err) { error.value = err.message }
  finally { selecting.value = null }
}
const statusLabel = (status) => ({
  matched: "найдено", not_found: "не найдено", ambiguous: "несколько вариантов", failed: "ошибка",
  skipped: "недоступно", pending: "в очереди", running: "выполняется", succeeded: "готово"
}[status] || status)
onMounted(load)
</script>

<template>
  <section class="card card--dark card-wide">
    <h2>Game Intelligence</h2>
    <p v-if="error" class="error">{{ error }}</p>
    <p v-if="notice" role="status">{{ notice }}</p>
    <p>Источники собирают статистику и события для игр, связанных с новостями. Сбор выполняется в фоне.</p>
    <h3>Источники</h3>
    <p>Источник определяет сервис сбора. Выключенный источник не собирает новые данные.</p>
    <ul>
      <li v-for="item in data.sources" :key="item.id">
        {{ item.name }} · {{ item.key }} · {{ item.enabled ? "включён" : "выключен" }}
        <button @click="editSource(item)">Изменить</button>
      </li>
    </ul>
    <form @submit.prevent="save('source', source)">
      <label>Тип источника <select v-model="source.key"><option value="steam">Steam</option><option value="rss">RSS/Atom</option></select></label>
      <label>Название в админке <input v-model="source.name" placeholder="Название" required></label>
      <label><input v-model="source.enabled" type="checkbox"> Включён</label>
      <button>Сохранить источник</button>
      <button type="button" @click="resetForms">Новая запись</button>
    </form>
    <h3>Выбор игры</h3>
    <p>Найдите игру из каталога, чтобы добавить профиль или алиас.</p>
    <form @submit.prevent="search">
      <input v-model="query" placeholder="Название игры">
      <button>Найти</button>
    </form>
    <select v-model="gameId">
      <option value="">Выберите игру</option>
      <option v-for="game in games" :key="game.id" :value="game.id">{{ game.name }}</option>
    </select>
    <h3>Профили источников</h3>
    <p>Профиль связывает игру с записью во внешнем сервисе. У каждой игры может быть один профиль каждого источника.</p>
    <form @submit.prevent="save('profile', { ...profile, game_id: gameId })">
      <label>Источник <select v-model="profile.source_id" required>
        <option value="">Источник</option>
        <option v-for="item in data.sources" :key="item.id" :value="item.id">{{ item.name }}</option>
      </select></label>
      <label>Внешний ID <input v-model="profile.external_id" placeholder="Например, Steam AppID" required></label>
      <small>Для Steam это число из адреса страницы /app/ID/. ID профиля с сохранёнными данными менять нельзя.</small>
      <label>URL RSS/Atom <input v-model="profile.feed_url" placeholder="https://…"></label>
      <small>Адрес ленты нужен только для RSS/Atom.</small>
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
    <p>Алиас — другое название игры для сопоставления с заголовками новостей.</p>
    <form @submit.prevent="save('alias', { game_id: gameId, name: alias })">
      <input v-model="alias" placeholder="Алиас" required>
      <button :disabled="!gameId">Добавить</button>
    </form>
    <ul><li v-for="item in data.aliases" :key="item.id">{{ item.game }} · {{ item.name }}
      <button @click="save('alias/' + item.id, {}, 'DELETE')">Удалить</button>
    </li></ul>
    <h3>Ручная проверка</h3>
    <p>Здесь остаются новости, для которых автоматическая связь пока не определена.</p>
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
    <p>Каждый запуск относится к новости, профилю и сборщику. «Недоступно» означает, что показатель не предоставлен. Нулевое значение не подставляется.</p>
    <ul><li v-for="run in data.runs" :key="run.id">
      #{{ run.id }} · {{ run.collector }} · {{ statusLabel(run.status) }} {{ run.error }}
      <button v-if="run.status === 'failed'" @click="save('run/' + run.id)">Повторить</button>
    </li></ul>
    <h3>Суточные измерения Steam</h3>
    <p>Ежедневно с 04:00 UTC собираются число игроков и отзывы для игр с профилем Steam. Измерения сохраняются для будущих графиков.</p>
    <ul><li v-for="run in (data.daily_runs || [])" :key="run.id">
      {{ run.date }} · {{ run.game }} · {{ run.collector }} · {{ statusLabel(run.status) }} {{ run.error }}
    </li></ul>
    <h3>Поиск Steam требует проверки</h3>
    <p>При совпадении названия выбирается игра с самой поздней датой выхода. Если игры нет в Steam, она пропускается. Здесь остаются случаи без однозначного выбора.</p>
    <ul><li v-for="item in data.steam_lookups" :key="item.game_id">
      <strong>{{ item.game }}</strong> · {{ statusLabel(item.status) }} {{ item.error }}
      <button @click="save('steam_skip/' + item.game_id)">Пропустить</button>
      <label v-if="item.articles?.length">Новость для сбора
        <select v-model="selectedArticles[item.game_id]">
          <option v-for="article in item.articles" :key="article.id" :value="article.id">{{ article.title }}</option>
        </select>
      </label>
      <p v-else>Связанных новостей нет. Можно сохранить только профиль.</p>
      <div v-for="candidate in item.candidates" :key="candidate.id">
        {{ candidate.name }} <span v-if="candidate.release_date">· {{ candidate.release_date }}</span> · <a :href="`https://store.steampowered.com/app/${candidate.id}/`" target="_blank" rel="noopener noreferrer">AppID {{ candidate.id }} ↗</a>
        <button :disabled="selecting === item.game_id" @click="selectCandidate(item, candidate)">Выбрать и собрать</button>
      </div>
    </li></ul>
  </section>
</template>

<style scoped>
form label, li > label { display: inline-flex; flex-direction: column; gap: .25rem; margin: .25rem .5rem .5rem 0; }
small { display: block; opacity: .8; margin-bottom: .5rem; }
li { margin-block: .6rem; }
</style>
