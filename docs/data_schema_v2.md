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