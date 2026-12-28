# Caravans

Экономический рогалик-забег: караван, карта из 12 слоёв, торговля с разбросом цен,
статусы, лор-кодекс. Цель акта — выйти в плюс, не уйти в банкротство.

## Статус

MVP, акт 1. Играбельно от старта до итогов.

## Требования

- Godot 4.8
- Рендерер Compatibility (OpenGL 3.3)

## Запуск

bash
godot --path .                      # играть
godot --headless --editor --quit    # первичный импорт ассетов
godot --headless --path . tests/TestRunner.tscn   # тесты

## Документы

- `TZV3.md` — источник истины по акту 1.
- `RoadmapV3.md` — план работ до приёмки V3.
- `docs/acceptance.md` — критерии приёмки §19.
- `docs/manual_qa.md` — ручной чек-лист.
- `docs/data_schema_v2.md` — схема данных и ключей локализации.
- `TZ.md`, `TZV2.md`, `RoadmapV2.md` — архив и черновик следующей версии.

## Проверки

godot --headless --rendering-driver opengl3 --path . tests/ValidateData.tscn
godot --headless --rendering-driver opengl3 --path . tests/TestRunner.tscn
python3 -c "import json;json.load(open('data/loc_ru.json',encoding='utf-8'))"

CI на `Masta` гоняет те же шаги плюс проверку чтения `loc_ru.json`.
docs/progress.md — статусы приводятся к факту:

markdown
# Прогресс

## V3.0
- 0.1 — сделано
- 0.2 — сделано (README: TZ V3, команды CI)
- 0.3 — сделано (acceptance.md по §19, PASS сняты)
- 0.4 — сделано
- 0.5 — сделано

## V3.1
- 1.1–1.9 — сделано, включая досмотр по грузу, `guard_fine`, тик `price_mod`,
  лимиты выдачи, журнал из меню, имя статуса и фракции, тесты

## V3.2
- 2.1 — сделано (ключи товаров, городов, фракций, статусов)
- 2.2 — сделано (ключи POI, выборов, результатов, слухов, лора)
- 2.3 — не начато (тест локализации)
- 2.4 — сделано
- 2.5 — не начато (seed на итогах)

## V3.3
- 3.1 — сделано (features 4.8)
- 3.2 — сделано (CI: чтение `loc_ru.json`)
- 3.3 — не начато (экспорт)
- 3.4 — сделано
- 3.5 — сделано

## V3.4
- 4.1–4.4 — не начато
- 4.5 — сделано

