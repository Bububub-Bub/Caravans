cat > docs/shop_roadmap.md << 'EOF'
# Дорожная карта: Лавка (Shop System)

> Формат: фазы → задачи (`SX.Y`) → критерий готовности (DoD).
> Перед началом каждой фазы сверяться с `docs/shop_design.md` и `docs/shop_tz.md`.
> Команды проверки выполнять из корня `Caravans`.

## Обзор фаз

| Фаза | Название | Цель |
|---|---|---|
| S0 | Ревизия JSON и схемы | Привести примеры `shops.json`/`customers.json` к единому стилю |
| S1 | Def-классы и загрузка | `ShopDef`, `CustomerDef`, `DataLoader` |
| S2 | Валидация и локализация | `DataValidator`, ключи, `LocTest` |
| S3 | `GameState` и эффект | `shop_session`, `open_shop`, сериализация |
| S4 | `ShopSystem` (логика) | старт/полки/визиты/финиш + тесты |
| S5 | `CustomerSimulator` | выбор покупателя и решение + тесты |
| S6 | UI лавки | `ShopScreen` + вкладка в `CityScreen` |
| S7 | Интеграция статусов/репутации | бонусы визитов, порог цены |
| S8 | Регрессия и приёмка | все тесты, CI, ручной чек-лист |

---

## S0. Ревизия JSON и схемы

**S0.1 — Проверить `data/shops.json` и `data/customers.json`**
- Depends on: —
- Что сделать: убедиться, что поля и имена ключей соответствуют `docs/shop_design.md` §4; при необходимости привести к единому стилю.
- DoD: файлы валидный JSON; все обязательные поля присутствуют.

**S0.2 — Зафиксировать правило ключей локализации**
- Depends on: S0.1
- Что сделать: выписать список ключей `SHOP_*`, `CUSTOMER_*` в `docs/shop_design.md` (или отдельный `docs/shop_loc_keys.md`).
- DoD: список ключей согласован с §5 `shop_tz.md`.

---

## S1. Def-классы и загрузка

**S1.1 — `ShopDef`**
- Depends on: S0.2
- Что сделать: `scripts/data/shop_def.gd`, `class_name ShopDef`, поля по §4.1, `apply_dict`.
- DoD: компилируется; тест парсинга минимального примера.

**S1.2 — `CustomerDef`**
- Depends on: S0.2
- Что сделать: `scripts/data/customer_def.gd`, `class_name CustomerDef`, поля по §4.2, `apply_dict`.
- DoD: компилируется; тест парсинга.

**S1.3 — `DataLoader`**
- Depends on: S1.1, S1.2
- Что сделать: загрузка `shops.json` и `customers.json` в статические словари `DataLoader.shops` и `DataLoader.customers`.
- DoD: после `load_all()` словари заполнены; есть `push_error` при отсутствии файла.

---

## S2. Валидация и локализация

**S2.1 — Проверки в `DataValidator`**
- Depends on: S1.3
- Что сделать: проверки из §6 `shop_tz.md`.
- DoD: `ValidateData.tscn` зелёный; при битых данных валидатор возвращает ошибки.

**S2.2 — Ключи в `data/loc_ru.json`**
- Depends on: S2.1
- Что сделать: добавить `SHOP_*`, `CUSTOMER_*`, UI-ключи; значения совпадают с резервными текстами из JSON (требование `LocTest`).
- DoD: `python3 tools/check_localization.py` без ошибок; `LocTest.tscn` зелёный.

---

## S3. `GameState` и эффект

**S3.1 — Поле `shop_session`**
- Depends on: S2.2
- Что сделать: добавить `var shop_session: Dictionary = {}` в `GameState`; сериализация `shopSession` в `to_dict`/`apply_dict` (с `duplicate(true)`).
- DoD: round-trip тест состояния с непустой сессией.

**S3.2 — Эффект `open_shop`**
- Depends on: S3.1
- Что сделать: добавить обработку в `EffectExecutor`; если `cityId` не указан — текущий город.
- DoD: юнит-тест: эффект эмитит/открывает сессию (через `ShopSystem.start_session` или сигнал).

---

## S4. `ShopSystem`

**S4.1 — `start_session` / `finish_session`**
- Depends on: S3.2
- Что сделать: реализовать в `scripts/core/shop_system.gd`; `start_session` валидирует `shop_id`, создаёт структуру; `finish_session` возвращает непроданное, очищает сессию, возвращает summary.
- DoD: тесты на старт/финиш.

**S4.2 — `place_item` / `remove_item`**
- Depends on: S4.1
- Что сделать: выкладка/снятие с полки через `inventory_add`/`inventory_remove`.
- DoD: тесты на успех, нехватку товара, переполнение полок.

**S4.3 — `next_visit` (каркас)**
- Depends on: S4.2
- Что сделать: уменьшение `visitsLeft`, вызов `CustomerSimulator`, запись в `log`; пока исход можно захардкодить `leave`, затем заменить в S5.
- DoD: `visitsLeft` уменьшается, лог пополняется.

---

## S5. `CustomerSimulator`

**S5.1 — `pick_customer`**
- Depends on: S4.3
- Что сделать: выбор архетипа из `customerPool` с учётом `rng`.
- DoD: детерминизм по seed.

**S5.2 — `decide`**
- Depends on: S5.1
- Что сделать: формулы §3.6; числа вынести в `map_weights.json` (`shop_balance`).
- DoD: тесты на `buy`/`haggle`/`leave`; порог учитывает `priceTolerance`, город и статусы.

**S5.3 — Влияние статусов и репутации**
- Depends on: S5.2
- Что сделать: `visitBonus` от статусов, `threshold` от репутации.
- DoD: тесты на `blessed`/`cursed` и rep ±2.

---

## S6. UI лавки

**S6.1 — `ShopScreen.tscn`**
- Depends on: S5.3
- Что сделать: сцена по §4 `shop_tz.md`; скрипт `scripts/ui/shop_screen.gd`.
- DoD: экран открывается, элементы на месте.

**S6.2 — Вкладка в `CityScreen`**
- Depends on: S6.1
- Что сделать: добавить вкладку/кнопку «Лавка»; открывать `ShopScreen` или встраивать панель.
- DoD: из города можно открыть лавку, «Уйти» возвращает.

**S6.3 — Поток визитов и сводка**
- Depends on: S6.2
- Что сделать: кнопки «Следующий покупатель», «Завершить», лог, финальная сводка.
- DoD: ручной прогон сессии от старта до финиша.

---

## S7. Интеграция статусов/репутации (если не сделано в S5.3)

**S7.1 — `shop_license` (опционально, вариант B)**
- Depends on: S6.3
- Что сделать: статус `shop_license`, проверка перед `start_session`; выдача через существующий POI-эффект `status_add`.
- DoD: без статуса лавка недоступна; со статусом — доступна.

---

## S8. Регрессия и приёмка

**S8.1 — Прогон всех тестов**
- Depends on: S7.1 (или S6.3, если S7 пропущен)
- Что сделать:
  ```bash
  python3 tools/check_localization.py
  godot --headless --path . tests/ValidateData.tscn
  godot --headless --path . tests/LocTest.tscn
  godot --headless --path . tests/TestRunner.tscn
  ```
- DoD: все зелёные.

**S8.2 — Ручной чек-лист**
- Depends on: S8.1
- Что сделать: открыть город, лавку, выложить товар, назначить цену, прогнать визиты, завершить, проверить инвентарь/деньги; сохранить и загрузить в середине сессии.
- DoD: чек-лист пройден; баги заведены и исправлены.

**S8.3 — Обновить `docs/progress.md` и `docs/acceptance.md`**
- Depends on: S8.2
- Что сделать: отметить фазы S0–S8, зафиксировать известные ограничения.
- DoD: документация актуальна.

---

## Примечания

- Все GDScript-файлы — с отступами табами (как в проекте).
- Новые JSON — единый стиль с уже существующими `data/*.json`.
- Не менять `MapGenerator`/`MapGraph.validate` (вариант C не входит в MVP).
- Сборки — только в GitHub Releases, не в Git.
EOF
