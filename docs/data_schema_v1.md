# Схема данных V1 (фактическая, до версионирования)

Файлы — плоские JSON-массивы без `schema_version`.

- goods: id, name, basePrice, weight, category, illegal, tags[]
- cities: id, name, faction, priceModifiers{}, buyDiscount, sellBonus, rumors[], loreFragmentIds[]
- poi: id, subtype, title, text, loreFragmentId, choices[{id,label,condition,effects[],resultText}]
- statuses: id, name, kind, duration, durationType, modifiers[], description
- lore: id, title, category, text
- map_weights: node_type_weights{}, poi_subtype_weights{}, map{}, balance{}

Ограничения: нет версии, нет миграций, валидатор проверяет только ссылки.