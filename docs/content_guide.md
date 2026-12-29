Репозиторий **Caravans** — это data-driven проект: игровая логика вынесена в JSON-файлы (`data/*.json`), а схема V2 описана в `docs/data_schema_v2.md`. Новый контент добавляется без изменения кода.

Основной принцип: **данные + локализация + валидация**.

---

## 1. Новый товар

- Добавьте объект в `data/goods.json` (внутри массива `items`).
- Обязательные поля:
  - `id`
  - `name` (резервный текст)
  - `name_key` (`GOOD_<ID>_NAME`)
  - `basePrice` (целое ≥ 1)
  - `weight` (целое ≥ 0)
  - `category` (`bulk`, `common`, `luxury`, `illegal`)
  - `illegal` (bool, опционально)
  - `tags` (массив, опционально)
- **Важно:** для каждого товара должен существовать хотя бы один город с множителем цены `< 1.0` и хотя бы один с `> 1.2`.
- Добавьте перевод в `data/loc_ru.json` по ключу `GOOD_<ID>_NAME`.
- Добавьте иконку в `assets/icons/goods/` (`.svg` или `.png`, как в `ui_kit.gd`).

---

## 2. Новый город или изменение цен

- Добавьте объект в `data/cities.json`.
- Поля:
  - `id`
  - `name`
  - `name_key` (`CITY_<ID>_NAME`)
  - `faction` (из `map_weights.data.factions`)
  - `priceModifiers` (товар → множитель)
  - `buyDiscount`
  - `sellBonus`
  - `rumors` (резервные тексты)
  - `rumor_keys` (`RUMOR_<ID>_<N>`)
  - `loreFragmentIds`
- Для изменения цен достаточно поправить `priceModifiers` у существующего города.
- Переводы: `CITY_<ID>_NAME` и `RUMOR_<ID>_<N>` в `loc_ru.json`.

---

## 3. Новая точка интереса (событие)

- Добавьте объект в `data/poi.json`.
- Поля:
  - `id`
  - `subtype` (`bandit_camp`, `guard_post`, `ruins`, `shrine`, `tavern`)
  - `title` / `title_key` (`POI_<ID>_TITLE`)
  - `text` / `text_key` (`POI_<ID>_TEXT`)
  - `loreFragmentId`
  - `choices` (непустой массив)
- Каждый `choice`:
  - `id`
  - `label` / `label_key` (`POI_<ID>_CHOICE_<N>`)
  - `condition` (выражение или `"true"`)
  - `effects` (непустой массив)
  - `resultText` / `resultText_key` (`POI_<ID>_RESULT_<N>`)
- **Правило:** в каждой POI должен быть хотя бы один безусловный вариант (`condition: "true"` или пустая строка).
- Эффекты описаны в `docs/data_schema_v2.md` (секция «Эффекты»).
- Переводы: `POI_<ID>_TITLE`, `POI_<ID>_TEXT`, `POI_<ID>_CHOICE_<N>`, `POI_<ID>_RESULT_<N>` в `loc_ru.json`.

---

## 4. Новый статус

- Добавьте объект в `data/statuses.json`.
- Поля:
  - `id`
  - `name` / `name_key` (`STATUS_<ID>_NAME`)
  - `description` / `description_key` (`STATUS_<ID>_DESC`)
  - `kind` (`buff` / `debuff`)
  - `duration` (целое ≥ 1)
  - `durationType` (`moves`)
  - `modifiers` (массив `{target, op, value}`)
- `target` может быть `buy_price`, `sell_price`, `poi_risk`, `guard_fine` или `block_good:<id>`.
- Переводы: `STATUS_<ID>_NAME`, `STATUS_<ID>_DESC`.

---

## 5. Новый фрагмент лора

- Добавьте объект в `data/lore.json`.
- Поля:
  - `id`
  - `title` / `title_key` (`LORE_<ID>_TITLE`)
  - `text` / `text_key` (`LORE_<ID>_TEXT`)
  - `category` (`history`, `factions`, `places`, `people`)
- Переводы: `LORE_<ID>_TITLE`, `LORE_<ID>_TEXT`.

---

## 6. Локализация

- Все тексты для игрока берутся из `data/loc_ru.json` по ключам из `*_key`.
- Ключи — заглавные латинские буквы с цифрами и подчёркиваниями, без дублей.
- Для интерфейса используются существующие группы (`MENU_`, `HUD_`, `CITY_`, `POI_`, `CAT_`, `MSG_`, `TRADE_` и т.д.).

---

## 7. Проверка

После любых правок запустите:

```bash
python3 tools/check_localization.py
godot --headless --path . tests/ValidateData.tscn
godot --headless --path . tests/TestRunner.tscn

