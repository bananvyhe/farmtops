<script setup>
import { ref, watch } from "vue"
import { useRoute } from "vue-router"
import { api } from "../api"

const route = useRoute()
const data = ref(null)
const error = ref("")
watch(() => route.params.id, async (id) => {
  data.value = null
  error.value = ""
  try { data.value = await api.gameIntelligence(id) }
  catch (err) { error.value = err.message }
}, { immediate: true })
const format = (value) => value == null ? "—" : Number(value).toLocaleString("ru-RU", { maximumFractionDigits: 2 })
</script>

<template>
  <main class="card card--dark">
    <p v-if="error" class="error">{{ error }}</p>
    <p v-else-if="!data">Загрузка…</p>
    <template v-else>
      <h1>{{ data.game.name }}</h1>
      <h2>Статистика за 90 дней</h2>
      <p v-if="!data.series.length">Измерений пока нет.</p>
      <section v-for="series in data.series" :key="series.source + series.metric" class="card">
        <h3>{{ series.metric }} · {{ series.source }}</h3>
        <p>Среднее {{ format(series.average) }} {{ series.unit }} · Изменение {{ format(series.change_percent) }}%</p>
        <p>Измерений {{ series.sample_count }}</p>
        <details>
          <summary>История измерений</summary>
          <ul><li v-for="point in series.points" :key="point.observed_at">{{ new Date(point.observed_at).toLocaleString("ru-RU") }} · {{ format(point.value) }}</li></ul>
        </details>
      </section>
      <h2>Последние события</h2>
      <p>Упоминания обновлений за 7 дней · {{ format(data.activity.update_mentions_7d) }} · изменение {{ format(data.activity.change) }}</p>
      <p>Оценка по заголовкам полученных событий.</p>
      <p v-if="!data.events.length">Событий пока нет.</p>
      <ul><li v-for="(event, i) in data.events" :key="i">{{ event.title || event.kind }} · {{ new Date(event.occurred_at).toLocaleDateString("ru-RU") }}</li></ul>
    </template>
  </main>
</template>
