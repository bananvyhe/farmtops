<script setup>
import { computed, ref, watch } from "vue"
import { Line } from "vue-chartjs"
import {
  Chart as ChartJS, LineController, LineElement, PointElement,
  LinearScale, Tooltip, Filler
} from "chart.js"

ChartJS.register(LineController, LineElement, PointElement, LinearScale, Tooltip, Filler)

const props = defineProps({ history: { type: Object, required: true } })
const metrics = [
  { key: "players", label: "Онлайн" },
  { key: "reviews", label: "Отзывы" }
]
const available = computed(() => metrics.filter(metric => props.history[metric.key]?.length >= 2))
const selected = ref("players")
watch(available, list => {
  if (!list.some(metric => metric.key === selected.value)) selected.value = list[0]?.key
}, { immediate: true })
const points = computed(() => props.history[selected.value] || [])
const formatNumber = value => new Intl.NumberFormat("ru-RU", { maximumFractionDigits: 1 }).format(value)
const formatDate = value => new Intl.DateTimeFormat("ru-RU", {
  day: "numeric", month: "short", timeZone: "UTC"
}).format(new Date(value))
const chartData = computed(() => ({
  datasets: [{
    label: selected.value === "players" ? "Средний онлайн" : "Среднее число отзывов",
    data: points.value.map(point => ({ x: Date.parse(point.date), y: Number(point.value) })),
    borderColor: "#69b9ff",
    backgroundColor: "rgba(105, 185, 255, 0.13)",
    fill: true,
    tension: 0.15,
    pointRadius: 3,
    pointHoverRadius: 5
  }]
}))
const chartOptions = {
  responsive: true,
  maintainAspectRatio: false,
  animation: false,
  scales: {
    x: {
      type: "linear",
      ticks: { color: "#b9c3d2", maxTicksLimit: 6, callback: value => formatDate(value) },
      grid: { color: "rgba(180, 195, 210, 0.12)" }
    },
    y: {
      beginAtZero: true,
      ticks: { color: "#b9c3d2", callback: value => formatNumber(value) },
      grid: { color: "rgba(180, 195, 210, 0.12)" }
    }
  },
  plugins: {
    tooltip: {
      callbacks: {
        title: items => items.length ? formatDate(items[0].parsed.x) : "",
        label: item => `${item.dataset.label}: ${formatNumber(item.parsed.y)}`
      }
    }
  }
}
</script>

<template>
  <section v-if="available.length" class="steam-history">
    <h2>Динамика Steam</h2>
    <p>Средние значения по дням за последние 30 дней. Даты указаны по UTC.</p>
    <div v-if="available.length > 1" class="metric-switch">
      <button v-for="metric in available" :key="metric.key" type="button"
        :aria-pressed="selected === metric.key" @click="selected = metric.key">
        {{ metric.label }}
      </button>
    </div>
    <div class="chart-area">
      <Line :data="chartData" :options="chartOptions" role="img"
        :aria-label="selected === 'players' ? 'График среднего онлайна Steam' : 'График среднего числа отзывов Steam'" />
    </div>
    <details>
      <summary>Данные графика</summary>
      <ul>
        <li v-for="point in points" :key="point.date">{{ formatDate(point.date) }} · {{ formatNumber(point.value) }}</li>
      </ul>
    </details>
  </section>
</template>

<style scoped>
.steam-history { margin: 1.5rem 0; padding: 1rem; border: 1px solid #354354; border-radius: 12px; }
.steam-history h2 { font-size: 1.25rem; margin-bottom: .35rem; }
.steam-history p { color: #b9c3d2; font-size: .9rem; }
.metric-switch { display: flex; gap: .5rem; margin: .75rem 0; }
.metric-switch button { border: 1px solid #64748b; border-radius: 20px; padding: .3rem .8rem; }
.metric-switch button[aria-pressed="true"] { background: #24577d; border-color: #69b9ff; }
.chart-area { position: relative; height: clamp(200px, 35vw, 320px); margin: 1rem 0; }
summary { cursor: pointer; }
</style>
