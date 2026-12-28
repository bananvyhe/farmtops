<script setup>
import { computed, defineAsyncComponent, onMounted, ref, watch } from "vue"
import { useRoute, useRouter } from "vue-router"
import { api } from "../api"
import { useNewsUiStore } from "../stores/newsUi"
import { sessionState } from "../useSession"
import { setSeo } from "../seo"
import NewsGameActions from "../components/NewsGameActions.vue"
import PrimeOverlapGrid from "../components/PrimeOverlapGrid.vue"

const SteamHistoryChart = defineAsyncComponent(() => import("../components/SteamHistoryChart.vue"))

const route = useRoute()
const router = useRouter()
const article = ref(null)
const loading = ref(false)
const error = ref("")
const newsUi = useNewsUiStore()
const showGamePrimeOverlaps = ref(false)
const gamePrimeOverlaps = ref([])
const primeStartsAt = ref("")
const loadingGamePrimeOverlaps = ref(false)
const gamePrimeError = ref("")
const failedArticleImage = ref(false)

async function toggleGamePrimeOverlaps() {
  if (!showGamePrimeOverlaps.value || !article.value?.game?.id) return
  loadingGamePrimeOverlaps.value = true
  gamePrimeError.value = ""
  try {
    const data = await api.publicGamePrimeOverlaps(article.value.game.id)
    gamePrimeOverlaps.value = data.overlaps || []
    primeStartsAt.value = data.starts_at || ""
  } catch (err) {
    gamePrimeError.value = err.message
    gamePrimeOverlaps.value = []
  } finally {
    loadingGamePrimeOverlaps.value = false
  }
}

const formatDate = (value) => {
  if (!value) return "—"
  return new Intl.DateTimeFormat("ru-RU", {
    dateStyle: "medium",
    timeStyle: "short"
  }).format(new Date(value))
}

const steamStats = computed(() => article.value?.steam_stats)
const positivePercent = computed(() => {
  const { positive, negative } = steamStats.value || {}
  if (positive == null || negative == null || positive + negative === 0) return null
  return Math.round(100 * positive / (positive + negative))
})
const formatNumber = (value) => new Intl.NumberFormat("ru-RU").format(value)

const escapeHtml = (value) =>
  value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;")

const bodyHtml = computed(() => {
  if (!article.value) return ""

  const richHtml = article.value.body_html || ""
  const plainText = article.value.body_text || ""
  const richHtmlLooksComplete = richHtml && richHtml.length >= Math.max(400, plainText.length)

  if (richHtmlLooksComplete) return richHtml
  if (plainText) {
    return plainText
      .split(/\n{2,}/)
      .map((paragraph) => `<p>${escapeHtml(paragraph).replace(/\n/g, "<br>")}</p>`)
      .join("")
  }
  return richHtml
})

const articleDescription = computed(() => {
  if (!article.value) return "Открыть новость Farmspot."

  const text = article.value.preview_text || article.value.body_text || article.value.title || ""
  return text.replace(/\s+/g, " ").trim()
})

const articleKeywords = computed(() => {
  if (!article.value) return []

  const gameName = article.value.game?.name
  const tagNames = Array.isArray(article.value.tags) ? article.value.tags.map((tag) => tag.name) : []
  if (!gameName && tagNames.length === 0) return []

  return [
    ...(gameName ? [gameName] : []),
    ...tagNames,
    "онлайн",
    "mmo",
    "mmorpg",
    "подбор игроков",
    "подбор прайма",
    "лфп",
    "лфг"
  ]
})

const articleTags = computed(() => {
  if (!article.value) return []

  const gameName = article.value.game?.name
  const tagNames = Array.isArray(article.value.tags) ? article.value.tags.map((tag) => tag.name) : []

  return [...new Set([...(gameName ? [gameName] : []), ...tagNames])]
})

watch(
  () => article.value,
  (nextArticle) => {
    if (!nextArticle) {
      setSeo({
        title: "Новость",
        description: "Открыть новость Farmspot.",
        canonicalPath: `/news/${route.params.id}`,
        robots: "index, follow"
      })
      return
    }

    setSeo({
      title: nextArticle.title,
      description: articleDescription.value,
      canonicalPath: `/news/${nextArticle.id}`,
      type: "article",
      image: nextArticle.image_url || nextArticle.preview_image_url,
      publishedTime: nextArticle.published_at || nextArticle.fetched_at,
      keywords: articleKeywords.value,
      articleTags: articleTags.value
    })
  },
  { immediate: true }
)

function syncGameBookmarkInArticle(bookmarked, bookmarksCount, game = null) {
  if (!article.value?.game) return

  const gamePatch = game ? { ...game } : {
    bookmarked,
    ...(typeof bookmarksCount === "number" ? { bookmarks_count: bookmarksCount } : {}),
    ...(typeof game?.can_create_shard === "boolean" ? { can_create_shard: game.can_create_shard } : {})
  }

  article.value = {
    ...article.value,
    game: {
      ...article.value.game,
      ...gamePatch
    }
  }

  newsUi.updateGameState(article.value.game.id, gamePatch)
}

async function loadArticle() {
  loading.value = true
  failedArticleImage.value = false
  error.value = ""
  showGamePrimeOverlaps.value = false
  gamePrimeOverlaps.value = []
  primeStartsAt.value = ""
  gamePrimeError.value = ""

  try {
    const data = await api.newsArticle(route.params.id)
    article.value = data.article

    if (data.article?.game?.id) {
      showGamePrimeOverlaps.value = true
      toggleGamePrimeOverlaps()
    }

    if (sessionState.authenticated && data.article?.id) {
      api.markNewsReads({ article_ids: [data.article.id] }).catch(() => {})
    }
  } catch (err) {
    if (err.status === 404) {
      article.value = null
      setSeo({
        title: "Новость не найдена",
        description: "Запрошенная новость не найдена.",
        canonicalPath: `/news/${route.params.id}`,
        robots: "noindex, nofollow"
      })
      error.value = "Запрошенная новость не найдена."
      return
    }

    setSeo({
      title: "Новость временно недоступна",
      description: "Не удалось загрузить новость. Попробуйте открыть страницу позже.",
      canonicalPath: `/news/${route.params.id}`,
      robots: "noindex, follow"
    })
    error.value = err.message
  } finally {
    loading.value = false
  }
}

watch(() => route.params.id, loadArticle, { immediate: true })

function markArticleImageFailed() {
  failedArticleImage.value = true
}

function closeArticle() {
  const backPath = window.history.state?.back
  if (typeof backPath === "string" && backPath.includes("/news")) {
    router.back()
    return
  }

  router.push({ path: "/news", query: route.query })
}

onMounted(() => {
  window.scrollTo({ top: 0, behavior: "auto" })
})
</script>

<template>
  <main class="news-article-page mt-0">
    <section class="news-article-shell card card--dark">
      <div v-if="loading">
        <v-skeleton-loader type="article, image, paragraph" />
      </div>

      <div v-else-if="article">
        <button type="button" class="news-article-back" @click="closeArticle">← Назад к ленте</button>

        <div class="news-article-meta">
          <span>{{ article.source_name }}</span>
          <span>{{ article.section_name }}</span>
          <span>{{ formatDate(article.published_at || article.fetched_at) }}</span>
        </div>

        <h1 class="news-article-title">{{ article.title }}</h1>

        <!--  <div v-if="article.full_article_available === false" class="news-article-note">
          Доступен только анонс статьи. Полный текст у источника сейчас недоступен.
        </div> -->

        <img
          v-if="article.image_url && !failedArticleImage"
          :src="article.image_url"
          :alt="article.title"
          class="news-article-image"
          loading="lazy"
          decoding="async"
          @error="markArticleImageFailed"
        >

        <div class="news-article-content" v-html="bodyHtml" />
        <section v-if="steamStats" class="article-steam-stats">
          <strong>Steam</strong>
          <span v-if="steamStats.players != null">{{ formatNumber(steamStats.players) }} игроков</span>
          <span v-if="steamStats.reviews != null">{{ formatNumber(steamStats.reviews) }} отзывов</span>
          <span v-if="positivePercent != null">{{ positivePercent }}% положительных</span>
          <small>Обновлено {{ formatDate(steamStats.observed_at) }}</small>
          <small v-if="article.intelligence_snapshot?.basis === 'collection_time'">Снимок сохранён при сборе {{ formatDate(article.intelligence_snapshot.captured_at) }}</small>
        </section>
        <SteamHistoryChart v-if="article.steam_history && Object.keys(article.steam_history).length"
          :history="article.steam_history" />
        <section v-if="article.steam_reviews?.length" class="article-steam-reviews">
          <strong>Свежие отзывы Steam</strong>
          <div class="steam-review-columns">
            <div v-for="group in [{ label: 'Положительные', positive: true }, { label: 'Отрицательные', positive: false }]"
              :key="group.label">
              <template v-if="article.steam_reviews.some(review => review.positive === group.positive)">
                <h3>{{ group.label }}</h3>
                <blockquote v-for="review in article.steam_reviews.filter(review => review.positive === group.positive)"
                  :key="review.excerpt + review.reviewed_at">
                  {{ review.excerpt }}
                  <footer>
                    {{ new Date(review.reviewed_at).toLocaleDateString("ru-RU") }}
                    <a v-if="review.source_url" :href="review.source_url" target="_blank" rel="noopener noreferrer">Steam ↗</a>
                  </footer>
                </blockquote>
              </template>
            </div>
          </div>
        </section>

        <div class="news-article-links">
          <a :href="article.canonical_url" target="_blank" rel="noreferrer">Открыть оригинал</a>
          <RouterLink v-if="article.game" :to="`/games/${article.game.id}`">Статистика игры</RouterLink>
          <NewsGameActions
            v-if="article"
            :article="article"
            @update-bookmark="({ bookmarked, bookmarks_count, game }) => syncGameBookmarkInArticle(bookmarked, bookmarks_count, game)"
          />
          <label v-if="article.game" class="checkbox game-prime-toggle">
            <input v-model="showGamePrimeOverlaps" type="checkbox" @change="toggleGamePrimeOverlaps">
            <span>Показать пересечения праймов для этой игры</span>
          </label>
          <v-btn color="primary" variant="flat" class="news-article-close" @click="closeArticle">Закрыть</v-btn>
        </div>
        <section v-if="showGamePrimeOverlaps" class="game-prime-card">
          <h2>Прайм-пересечения для {{ article.game.name }}</h2>
          <p class="muted">Здесь показаны только пользователи, которые следят за этой игрой и разрешили показывать себя.</p>
          <p v-if="loadingGamePrimeOverlaps" class="muted">Загружаем пересечения...</p>
          <p v-else-if="gamePrimeError" class="error">{{ gamePrimeError }}</p>
          <p v-else-if="!gamePrimeOverlaps.length" class="muted">Пока нет занятых слотов. Здесь появятся часы игроков, которые отметили эту игру и сохранили прайм-расписание в профиле.</p>
          <PrimeOverlapGrid v-if="!loadingGamePrimeOverlaps && !gamePrimeError" :overlaps="gamePrimeOverlaps" :starts-at="primeStartsAt" :cycle-days="14" />
        </section>
      </div>

      <div v-else class="news-article-empty">
        <h2>Новость не найдена</h2>
        <p v-if="error">{{ error }}</p>
      </div>
    </section>
  </main>
</template>

<style scoped>
.article-steam-stats {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: 0.35rem 1rem;
  padding: 0.65rem 0;
  border-block: 1px solid var(--farmspot-border, rgba(255, 255, 255, 0.16));
  font-size: 0.9rem;
}

.article-steam-stats small {
  opacity: 0.7;
}

.article-steam-reviews {
  margin-block: 0.75rem;
  font-size: 0.9rem;
}

.steam-review-columns {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 16rem), 1fr));
  gap: 0.75rem 1rem;
}

.article-steam-reviews h3 {
  font-size: 0.9rem;
  margin-block: 0.5rem;
}

.article-steam-reviews blockquote {
  margin: 0.5rem 0;
  padding-inline-start: 0.65rem;
  border-inline-start: 2px solid var(--farmspot-border, rgba(255, 255, 255, 0.2));
  overflow-wrap: anywhere;
}

.article-steam-reviews footer {
  opacity: 0.7;
  font-size: 0.8rem;
}

.news-article-page {
  min-height: calc(100vh - 7.5rem);
  margin-block-start: var(--space-xs);
  padding-block-end: var(--space-xl);
}

.news-article-shell {
  display: flex;
  flex-direction: column;
  gap: var(--space-m);
}

.news-article-back {
  display: inline-flex;
  margin-block-end: var(--space-s);
  color: var(--farmspot-link);
  text-decoration: none;
  text-transform: uppercase;
  letter-spacing: 0.12em;
  font-size: var(--step--1);
  line-height: var(--leading-tight);
  background: transparent;
  border: 0;
  padding: 0;
  cursor: pointer;
}

.news-article-meta {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2xs) var(--space-xs);
  color: var(--farmspot-text-on-dark-muted);
  margin-block-end: var(--space-s);
  align-items: center;
  font-size: var(--step--1);
  line-height: var(--leading-snug);
}

.news-article-game {
  cursor: pointer;
}

.news-article-world-button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-height: 2.25rem;
  padding: 0 var(--space-s);
  border-radius: 999px;
  border: 1px solid rgba(255, 222, 194, 0.22);
  background: rgba(199, 89, 35, 0.14);
  color: var(--farmspot-text-on-dark);
  font-weight: 700;
  letter-spacing: 0.02em;
  transition: background-color 120ms ease, border-color 120ms ease, transform 120ms ease, box-shadow 120ms ease;
}

.news-article-world-button:hover:not(:disabled) {
  transform: translateY(-1px);
  background: rgba(199, 89, 35, 0.24);
  border-color: rgba(255, 222, 194, 0.42);
  box-shadow: 0 10px 18px rgba(199, 89, 35, 0.18);
}

.news-article-world-button:disabled {
  opacity: 0.55;
  cursor: not-allowed;
}

.news-article-title {
  margin-block: 0 var(--space-s);
  max-width: none;
  font-size: clamp(2rem, 4vw, 3.15rem);
  line-height: var(--leading-display-lg);
  letter-spacing: -0.045em;
    color: transparent;
  background-image: linear-gradient(
    180deg,
    #f2f0ed 0 50%,
    #c9d7e6 50% 100%
  );
  background-size: 100% 1.02em;
  background-repeat: repeat-y;
  -webkit-background-clip: text;
  background-clip: text;
}
@media (max-width: 1380px) {
  .news-article-title {
    line-height: var(--leading-display);
  }
}
@media (max-width: 1060px) {
  .news-article-title {
    line-height: var(--leading-relaxed);
  }
}

.news-article-image {
  display: block;
  width: 100%;
  max-height: 520px;
  object-fit: cover;
  margin-block: var(--space-3xs) var(--space-2xs);
  border-radius: 1.25rem;
}

.news-article-note {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2xs);
  margin-block: 0 var(--space-s);
  padding: 0.35rem 0.65rem;
  border-radius: 999px;
  background: rgba(255, 196, 0, 0.14);
  color: var(--farmspot-text-on-dark);
  font-size: var(--step--1);
  line-height: var(--leading-tight);
  letter-spacing: 0.02em;
}

.news-article-content {
  max-width: 84ch;
  margin-inline: auto;
  padding-block-start: var(--space-3xs);
  color: var(--farmspot-text-on-dark);
  font-size: clamp(1.02rem, 0.22vw + 1rem, 1.1rem);
  line-height: var(--leading-body);
  overflow-wrap: anywhere;
  text-wrap: pretty;
  hyphens: auto;
}

.news-article-content :deep(p) {
  margin-block: 0 var(--space-s);
  line-height: var(--leading-body);
}
.news-article-content :deep(h1) {
  margin-block: 0 var(--space-s);
  max-width: none;
  font-size: clamp(2rem, 4vw, 2.15rem);
  line-height: var(--leading-display);
  letter-spacing: -0.045em;

}
.news-article-content :deep(h2),
.news-article-content :deep(h3),
.news-article-content :deep(h4) {
  margin-block: var(--space-l) var(--space-2xs);
  line-height: var(--leading-snug);
  color: var(--farmspot-text-on-dark);
  text-wrap: balance;
}

.news-article-content :deep(ul),
.news-article-content :deep(ol) {
  margin-block: 0 var(--space-s);
  padding-inline-start: 1.45rem;
  display: block;
}

.news-article-content :deep(li) {
  margin-block: 0 var(--space-2xs);
  padding-inline-start: 0.15rem;
  overflow-wrap: anywhere;
  line-height: var(--leading-body);
}

.news-article-content :deep(li::marker) {
  color: var(--farmspot-link);
}

.news-article-content :deep(li > p) {
  margin-block-end: var(--space-2xs);
}

.news-article-content :deep(li > p:last-child) {
  margin-block-end: 0;
}

.news-article-content :deep(li img),
.news-article-content :deep(li figure),
.news-article-content :deep(li pre),
.news-article-content :deep(li table),
.news-article-content :deep(li blockquote),
.news-article-content :deep(li iframe),
.news-article-content :deep(li video) {
  display: block;
  width: 100%;
  margin-block-start: var(--space-xs);
  float: none !important;
}

.news-article-content :deep(li img) {
  max-width: 100%;
  height: auto;
  object-fit: contain;
}

.news-article-content :deep(li figure) {
  margin-inline: 0;
}

.news-article-content :deep(li figure img) {
  margin-block-start: 0;
}

.news-article-content :deep(li a img) {
  display: block;
  width: 100%;
  margin-block-start: var(--space-xs);
}

.news-article-content :deep(blockquote) {
  margin-block: var(--space-m);
  padding-block: var(--space-s);
  padding-inline: var(--space-m);
  border-inline-start: 3px solid var(--farmspot-link);
  background: rgba(255, 255, 255, 0.04);
  border-radius: 0 1rem 1rem 0;
  color: #f0eeee;
  line-height: var(--leading-body);
}

.news-article-content :deep(blockquote.twitter-tweet),
.news-article-content :deep(blockquote.instagram-media) {
  max-width: 550px;
  width: 100%;
  box-sizing: border-box;
  overflow-wrap: anywhere;
  word-break: break-word;
}

.news-article-content :deep(blockquote.twitter-tweet p),
.news-article-content :deep(blockquote.instagram-media p) {
  margin-block-end: var(--space-xs);
}

.news-article-content :deep(blockquote.twitter-tweet a),
.news-article-content :deep(blockquote.instagram-media a) {
  color: var(--farmspot-link);
}

.news-article-content :deep(img),
.news-article-content :deep(video),
.news-article-content :deep(iframe) {
  max-width: 100%;
  height: auto;
  margin-block: var(--space-s);
}

.news-article-content :deep(iframe) {
  width: 100%;
  aspect-ratio: 16 / 9;
  border: 0;
}

.news-article-content :deep(table) {
  display: block;
  width: 100%;
  overflow-x: auto;
  border-collapse: collapse;
  margin-block: var(--space-s);
  border-radius: 0.875rem;
  background: rgba(255, 255, 255, 0.02);
}

.news-article-content :deep(th),
.news-article-content :deep(td) {
  padding-block: var(--space-xs);
  padding-inline: var(--space-s);
  border-bottom: 1px solid rgba(255, 255, 255, 0.08);
  line-height: var(--leading-body);
}

.news-article-content :deep(pre) {
  overflow-x: auto;
  padding-block: var(--space-s);
  padding-inline: var(--space-m);
  margin-block: var(--space-s);
  border-radius: 1rem;
  background: rgba(255, 255, 255, 0.06);
  line-height: var(--leading-body);
}

.news-article-content :deep(code) {
  padding-block: 0.15rem;
  padding-inline: 0.35rem;
  border-radius: 6px;
  background: rgba(255, 255, 255, 0.08);
}

.news-article-content :deep(a) {
  color: var(--farmspot-link);
}

.news-article-content :deep(.w4pl) {
  display: grid;
  gap: var(--space-s);
  margin-block: var(--space-m);
  padding: var(--space-s);
  border-radius: 1.125rem;
  background: rgba(255, 255, 255, 0.03);
  border: 1px solid rgba(255, 255, 255, 0.08);
}

.news-article-content :deep(.w4pl-inner) {
  display: block;
}

.news-article-content :deep(.roundupimg) {
  display: block;
  width: 75px;
  height: 75px;
  margin-block-end: var(--space-2xs);
  overflow: hidden;
  border-radius: 0.875rem;
  border: 1px solid rgba(255, 255, 255, 0.1);
}

.news-article-content :deep(.roundupimg img) {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  margin: 0;
}

.news-article-content :deep(.rounduplink) {
  display: block;
  min-width: 0;
  line-height: var(--leading-snug);
  margin-block-end: var(--space-3xs);
}

.news-article-content :deep(.rounduplink a) {
  font-weight: 700;
  color: #fff;
  text-decoration: none;
}

.news-article-content :deep(.w4pl br) {
  display: none;
}

.news-article-content :deep(.w4pl > p),
.news-article-content :deep(.w4pl > span),
.news-article-content :deep(.w4pl > a) {
  display: block;
}

.news-article-links {
  max-width: 72ch;
  margin-inline: auto;
  margin-block-start: var(--space-m);
  display: flex;
  align-items: center;
  gap: var(--space-xs) var(--space-s);
  flex-wrap: wrap;
  padding-block-start: var(--space-xs);
  border-top: 1px solid rgba(255, 255, 255, 0.08);
}

.news-article-links a {
  color: var(--farmspot-link);
  text-decoration: none;
  text-transform: uppercase;
  letter-spacing: 0.12em;
  font-size: var(--step--1);
  line-height: var(--leading-tight);
}

.news-article-empty {
  color: var(--farmspot-text-on-dark);
}
</style>
