# Файлы по этапам Game Intelligence

## 1. Аудит

Изменений файлов не было. Изучены `db/schema.rb`, модели, импорт,
задания Sidekiq, API и страницы Vue.

## 2. Базовая инфраструктура

Созданы

- `db/migrate/20261218000000_create_game_intelligence.rb`
- `app/models/game_source_profile.rb`
- `app/models/game_data_source.rb`
- `app/models/game_metric_definition.rb`
- `app/models/game_metric_observation.rb`
- `app/models/game_event.rb`
- `app/models/game_snapshot.rb`
- `app/models/news_game_snapshot.rb`
- `test/models/game_intelligence_test.rb`

Изменены `app/models/game.rb`, `app/models/news_article.rb`, `db/schema.rb`.

## 3. Сборщики

Созданы

- `db/migrate/20261218001000_create_game_collection_runs.rb`
- `app/models/game_collection_run.rb`
- `app/jobs/game_intelligence/dispatch_job.rb`
- `app/jobs/game_intelligence/collect_job.rb`
- `app/services/game_intelligence/collectors.rb`
- `app/services/game_intelligence/collectors/steam_base.rb`
- `app/services/game_intelligence/collectors/steam_current_players.rb`
- `app/services/game_intelligence/collectors/steam_reviews.rb`
- `app/services/game_intelligence/collectors/steam_news.rb`
- `app/services/game_intelligence/collectors/steam_store_details.rb`
- `app/services/game_intelligence/collectors/rss.rb`
- `app/services/game_intelligence/news_trigger.rb`
- `app/services/game_intelligence/persist_result.rb`
- `test/services/game_intelligence/collectors_test.rb`

Изменены `app/models/news_article_game.rb`, `app/models/news_article.rb`,
`app/models/game_source_profile.rb`, `app/services/news/section_crawler.rb`,
`db/schema.rb`.

## 4. Сопоставление

Созданы

- `db/migrate/20261218002000_create_game_matching.rb`
- `app/models/game_alias.rb`
- `app/models/game_match_review.rb`
- `app/jobs/game_intelligence/match_job.rb`
- `app/services/game_intelligence/game_matcher.rb`
- `test/services/game_intelligence/game_matcher_test.rb`

Изменены `app/models/game.rb`, `app/models/news_article.rb`,
`app/jobs/news_identify_game_job.rb`, `test/jobs/news_identify_game_job_test.rb`,
`db/schema.rb`.

## 5. Аналитика

Созданы

- `app/services/game_intelligence/metric_series.rb`
- `app/services/game_intelligence/activity_summary.rb`
- `test/services/game_intelligence/metric_series_test.rb`
- `test/services/game_intelligence/activity_summary_test.rb`

## 6. Снимки

Созданы `app/services/game_intelligence/capture_news_snapshot.rb` и
`test/services/game_intelligence/capture_news_snapshot_test.rb`.
Изменён `app/jobs/game_intelligence/dispatch_job.rb`.

## 7. Интерфейс

Созданы

- `app/controllers/api/admin/game_intelligence_controller.rb`
- `app/controllers/api/game_intelligence_controller.rb`
- `frontend/src/components/GameIntelligenceAdmin.vue`
- `frontend/src/pages/GameIntelligencePage.vue`

Изменены `config/routes.rb`, `app/controllers/api/news_controller.rb`,
`frontend/src/App.vue`, `frontend/src/api.js`, `frontend/src/main.js`,
`frontend/src/pages/AdminPage.vue`, `frontend/src/pages/NewsArticlePage.vue`.

## 8. Проверка

Созданы `test/jobs/game_intelligence/collect_job_test.rb`,
`docs/game_intelligence.md` и этот перечень.
Изменён `test/test_helper.rb`.

## Автоматический поиск Steam

Созданы

- `db/migrate/20261218003000_create_game_steam_lookups.rb`
- `app/models/game_steam_lookup.rb`
- `app/services/game_intelligence/steam_game_lookup.rb`
- `test/services/game_intelligence/steam_game_lookup_test.rb`

Изменены `app/jobs/game_intelligence/dispatch_job.rb`, `app/models/game.rb`,
`app/controllers/api/admin/game_intelligence_controller.rb`,
`frontend/src/components/GameIntelligenceAdmin.vue`,
`test/jobs/game_intelligence/collect_job_test.rb`, `db/schema.rb` и документация.

## Тестовые данные development

Добавлен `lib/tasks/game_intelligence.rake`. Обновлена документация
`docs/game_intelligence.md`.

## Выдержки из отзывов Steam

Созданы `db/migrate/20261218004000_create_game_review_excerpts.rb`,
`app/models/game_review_excerpt.rb`, сборщик
`app/services/game_intelligence/collectors/steam_review_excerpts.rb`,
`app/services/game_intelligence/latest_steam_reviews.rb` и тест сборщика.

Изменены модель профиля, реестр сборщиков, сохранение результатов, контроллер
новостей, страница новости, тест фонового задания и `db/schema.rb`.

## Резервное распознавание

Созданы миграция `20261218005000_add_recognition_to_game_match_reviews.rb`,
задание `app/jobs/game_intelligence/recognize_game_job.rb`,
`app/services/news/game_identification/error.rb` и тест задания.

Изменены сопоставление, модель проверки, прежний идентификатор и его клиент,
административный API и интерфейс, маршруты, rake-задача и схема.
