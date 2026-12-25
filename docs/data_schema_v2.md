# Схема данных V2

Каждый файл — объект `{"schema_version": 2, "items": [...]}`,
`map_weights` — `{"schema_version": 2, "data": {...}}`.
Массив верхнего уровня по-прежнему принимается (legacy, schema = 0).

## Обязательные поля и типы

- goods: id String, name String, basePrice Int ≥ 1, weight Int ≥ 0, category String, illegal Bool, tags[String]
- cities: id, name, faction String; priceModifiers{goodId: Float}; buyDiscount, sellBonus Float; rumors[String]; loreFragmentIds[String]
- poi: id, subtype, title, text String; loreFragmentId String; choices[] непустой; опционально steps[]
- choice: id, label, condition String; effects[] непустой; resultText String
- statuses: id, name, kind ∈ {buff, debuff}, duration Int ≥ 1, durationType String, modifiers[{target, op, value}], description
- lore: id, title, category ∈ {history, factions, places, people}, text

## Ссылочная целостность

`priceModifiers` → goods; `loreFragmentIds`, `loreFragmentId` → lore;
`statusId` → statuses; `goodId` → goods; `steps[].next_step_id` → steps того же POI.

## steps[] (заготовка фазы 2)

Шаг: `step_id`, `text`, `next_step_id`, `options[{label, condition, effects[], next_step_id}]`.
Логика исполнения появится в фазе 2, схема фиксируется сейчас.

## Резерв

`node_type_weights` — резерв. Генератор типов работает по слоям (§5.1 TZ V3),
поле не влияет на карту и не проверяется валидатором.

## factions

`factions` — обязательная карта `factionId → отображаемое имя`.
Каждая фракция, использованная городом, должна иметь имя. Сырой id в UI запрещён.

## map_weights.factions

Обязательная карта `factionId → отображаемое имя`. Каждая фракция, использованная
городом, обязана иметь имя. Сырой id фракции в UI запрещён (TZ V3 §7.6).

## map_weights.node_type_weights — резерв

Поле остаётся в данных, но генератор типов работает по слоям (TZ V3 §5.1).
Валидатор его не требует и не проверяет распределение.

## Числовые поля

JSON может отдавать `10.0` вместо `10`. Загрузчик приводит к int там, где правило
целое: цена, вес, длительность. Валидатор принимает оба вида.

## loc_ru.json

Строгий JSON без висячих запятых. Словарь `ключ → строка`, ключи латиницей в верхнем
регистре, для категорий — префикс (`CAT_`, `NODE_`, `MSG_`, `TRADE_`).

TZ V3 §16 требует ключи и для контента. Порядок работ: сначала UI, товары, статусы,
города, фракции; лор и тексты POI — вторым заходом в той же фазе.
