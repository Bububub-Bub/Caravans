# Схема данных V1

Архивное описание формата игровых данных до введения версионирования. Текущий формат описан в [data_schema_v2.md](data_schema_v2.md).

## Исходный формат

Файлы коллекций были плоскими JSON-массивами без `schema_version`. `map_weights.json` хранил параметры непосредственно в корневом объекте.

| Файл | Поля |
|---|---|
| `goods.json` | `id`, `name`, `basePrice`, `weight`, `category`, `illegal`, `tags[]` |
| `cities.json` | `id`, `name`, `faction`, `priceModifiers{}`, `buyDiscount`, `sellBonus`, `rumors[]`, `loreFragmentIds[]` |
| `poi.json` | `id`, `subtype`, `title`, `text`, `loreFragmentId`, `choices[{id, label, condition, effects[], resultText}]` |
| `statuses.json` | `id`, `name`, `kind`, `duration`, `durationType`, `modifiers[]`, `description` |
| `lore.json` | `id`, `title`, `category`, `text` |
| `map_weights.json` | `node_type_weights{}`, `poi_subtype_weights{}`, `map{}`, `balance{}` |

Интерфейс показывал тексты непосредственно из этих файлов. Проверка данных ограничивалась основными полями и ссылками.

## Перенос в V2

1. Сохраните копию исходных файлов `data/`.
2. Запустите из корня репозитория:

   ```bash
   godot --headless --path . tools/BumpSchema.tscn
   ```

   Инструмент оборачивает коллекции в `{schema_version: 2, items: [...]}`, а конфигурацию карты — в `{schema_version: 2, data: {...}}`. Он перезаписывает файлы данных на месте.
3. Добавьте недостающие поля V2, включая список фракций `factions`.
4. Добавьте ключи локализации ко всем текстам контента и запишите переводы в `data/loc_ru.json`.
5. Убедитесь, что в каждой точке интереса есть безусловный вариант выбора.
6. Выполните проверки:

   ```bash
   python3 tools/check_localization.py
   godot --headless --path . tests/ValidateData.tscn
   ```

Текущая игра читает плоский массив V1, но `DataValidator` сообщает об ошибке версии схемы: допустима только версия 2.

Версия игровых данных не связана с версией сохранений. Перенос старых сохранений выполняет `SaveSystem`; он описан в [data_schema_v2.md](data_schema_v2.md).
