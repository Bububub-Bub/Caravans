cat > docs/shop_tz.md << 'EOF'
# ТЗ: Лавка (Shop System)

> Версия: 1.0 (документация до реализации).
> Базируется на `docs/shop_design.md`. Не заменяет `docs/data_schema_v2.md`.

## 1. Цель

Добавить в игру подсистему «Лавка»: игрок выкладывает товары, назначает цены и обслуживает вероятностный поток покупателей в городе. Подсистема должна:
- быть data-driven;
- не ломать существующие тесты (`ValidateData.tscn`, `LocTest.tscn`, `TestRunner.tscn`);
- сериализоваться в `GameState`;
- использовать существующие `GoodDef`, `CityDef`, `StatusSystem`, `EconomySystem`.

## 2. Область работ (MVP)

- Вариант интеграции **A**: вкладка «Лавка» в `CityScreen`.
- Один и более шаблон лавки в `data/shops.json` на город.
- 3+ архетипа покупателей в `data/customers.json`.
- Сессия лавки: выкладка, цена, визиты, завершение.
- Сводка сессии.
- Локализация RU.
- Валидация и юнит-тесты.

Вне MVP: вариант B (`shop_license`), вариант C (узел карты), апгрейды, день/ночь.

## 3. Архитектура

### 3.1. Новые файлы

| Файл | Назначение |
|---|---|
| `scripts/data/shop_def.gd` | `class_name ShopDef` |
| `scripts/data/customer_def.gd` | `class_name CustomerDef` |
| `scripts/core/shop_system.gd` | `class_name ShopSystem` (статические методы) |
| `scripts/core/customer_simulator.gd` | `class_name CustomerSimulator` |
| `scenes/city/ShopScreen.tscn` | экран лавки |
| `scripts/ui/shop_screen.gd` | контроллер экрана |
| `tests/test_shop.gd` | юнит-тесты лавки |

### 3.2. Изменяемые файлы

| Файл | Что меняется |
|---|---|
| `scripts/data/data_loader.gd` | загрузка `shops.json`, `customers.json` |
| `scripts/data/data_validator.gd` | новые проверки ссылок и полей |
| `scripts/core/game_state.gd` | поле `shop_session` + `to_dict`/`apply_dict` |
| `scripts/core/effect_executor.gd` | эффект `open_shop` |
| `scripts/autoload/event_bus.gd` | сигналы лавки |
| `scripts/ui/city_screen.gd` | вкладка/кнопка «Лавка» |
| `scripts/ui/ui_kit.gd` | при необходимости хелперы UI |
| `data/loc_ru.json` | ключи `SHOP_*`, `CUSTOMER_*` |
| `tests/run_all.gd` | вызов `_suite_shop()` |
| `docs/progress.md` | отметки по фазам |

### 3.3. `GameState`

```gdscript
var shop_session: Dictionary = {}
# структура:
# {
#   "shopId": String,
#   "cityId": String,
#   "shelf": [ { "goodId": String, "qty": int, "price": int } ],
#   "visitsLeft": int,
#   "log": [ { "customerId": String, "goodId": String, "price": int, "outcome": String, "line": String } ],
#   "startMoney": int
# }
```

Сериализация: ключ `shopSession` в `to_dict()`, чтение в `apply_dict()` с `duplicate(true)`.

### 3.4. `ShopSystem` (API)

```gdscript
class_name ShopSystem

static func start_session(state: GameState, shop_id: String) -> bool
static func place_item(state: GameState, shelf_index: int, good_id: String, qty: int, price: int) -> bool
static func remove_item(state: GameState, shelf_index: int) -> bool
static func next_visit(state: GameState, rng: RandomNumberGenerator) -> Dictionary
static func finish_session(state: GameState) -> Dictionary
static func can_afford_slot(state: GameState) -> bool
```

Правила:
- `place_item` списывает `qty` из инвентаря (`inventory_remove`), кладёт на полку;
- `remove_item` возвращает товар в инвентарь (`inventory_add`);
- `next_visit` уменьшает `visitsLeft`, добавляет запись в `log`, применяет продажу при `outcome == "buy"|"haggle"` (деньги + удаление с полки);
- `finish_session` возвращает непроданное в инвентарь, очищает `shop_session`, возвращает сводку.

### 3.5. `CustomerSimulator` (API)

```gdscript
class_name CustomerSimulator

static func pick_customer(shop: ShopDef, rng: RandomNumberGenerator) -> CustomerDef
static func decide(customer: CustomerDef, good: GoodDef, price: int, state: GameState, city: CityDef) -> Dictionary
```

`decide` возвращает:
```gdscript
{ "outcome": "buy" | "haggle" | "leave", "finalPrice": int }
```

### 3.6. Формулы

```
perceived = good.base_price
          * city.price_modifiers[good.id] (если есть, иначе 1.0)
          * rep_mod
          * status_mod

threshold = perceived * customer.price_tolerance * shop.price_tolerance
```

где:
- `rep_mod = clamp(1.0 + 0.02 * rep_level, 0.7, 1.3)` (согласовать с `EconomySystem`);
- `status_mod` — множитель по активным статусам (`buy_price` / `sell_price` или отдельный target, если решим ввести).

Исход:
- `price <= threshold * 0.9` → `buy`, `finalPrice = price`;
- `threshold * 0.9 < price <= threshold * 1.1` → `haggle`, `finalPrice = round(price * 0.9)`;
- `price > threshold * 1.1` → `leave`, `finalPrice = 0`.

Числа (0.9 / 1.1 / 0.9) вынести в `data/map_weights.json` (секция `shop_balance`).

### 3.7. Эффект `open_shop`

В `EffectExecutor`:
```json
{ "type": "open_shop", "cityId": "city_ironford" }
```
Если `cityId` не указан — используется текущий город. Эффект только инициирует сессию (UI открывает экран), не выполняет торговлю.

### 3.8. `EventBus`

Добавить сигналы:
```gdscript
signal shop_opened(shop_id: String)
signal shop_closed(summary: Dictionary)
signal customer_served(entry: Dictionary)
```

## 4. UI

`ShopScreen.tscn` (или вкладка в `CityScreen`):
- заголовок (название лавки);
- панель полок: N слотов (иконка, qty, поле цены, кнопка «Снять»);
- панель инвентаря: список товаров с кнопкой «На полку»;
- лог визитов (ScrollContainer);
- нижняя панель: «Следующий покупатель», «Завершить сессию»;
- по завершении — сводка (доход, продано, непродано, визиты).

Правила:
- кнопка «На полку» неактивна, если слотов нет или товара нет в инвентаре;
- поле цены — целое ≥ 1;
- «Следующий покупатель» неактивна при `visitsLeft == 0`;
- «Завершить» доступна всегда (досрочное закрытие).

## 5. Локализация

Обязательные ключи в `data/loc_ru.json`:
- `SHOP_<ID>_NAME` — названия лавок;
- `CUSTOMER_<ID>_NAME` — архетипы;
- `SHOP_UI_TITLE`, `SHOP_UI_SHELF`, `SHOP_UI_PRICE`, `SHOP_UI_PLACE`, `SHOP_UI_REMOVE`, `SHOP_UI_NEXT`, `SHOP_UI_FINISH`, `SHOP_UI_LOG_EMPTY`, `SHOP_UI_PROFIT`, `SHOP_UI_LOSS`;
- `CUSTOMER_<ID>_REACTION_BUY_<N>`, `CUSTOMER_<ID>_REACTION_HAGGLE_<N>`, `CUSTOMER_<ID>_REACTION_LEAVE_<N>`.

Важно: `LocTest` требует, чтобы перевод по ключу совпадал с резервным текстом (как для городов/POI). Это нужно соблюсти для всех новых ключей.

## 6. Валидация

`DataValidator` дополнительно проверяет:
- `shops.json`: `cityId` ∈ `cities.json`; `customerPool[]` ∈ `customers.json`; `shelfSlots >= 1`; `customerVisits >= 1`; `priceTolerance > 0`;
- `customers.json`: `budget >= 1`; `priceTolerance > 0`; `preferredCategories` ⊆ допустимые категории;
- все `*_key` существуют в `loc_ru.json` и совпадают с резервным текстом.

## 7. Тесты

Юнит-тесты (`tests/test_shop.gd`, подключаются в `run_all.gd`):
1. `start_session` создаёт сессию, `shelf` размера `shelfSlots`, `visitsLeft == customerVisits`.
2. `place_item` списывает товар, кладёт на полку; при нехватке товара/слотов — false.
3. `remove_item` возвращает товар в инвентарь.
4. `next_visit` детерминирован по seed.
5. `decide`: низкая цена → `buy`, средняя → `haggle`, высокая → `leave`.
6. `finish_session`: деньги зачислены, непродано возвращено, `shop_session` пуст.
7. Влияние статусов (`blessed`/`cursed`) на `visitBonus` или `threshold`.
8. Влияние репутации на `threshold`.
9. Round-trip `GameState` с активной сессией.

Регрессия:
- `TestRunner.tscn` зелёный;
- `ValidateData.tscn` зелёный;
- `LocTest.tscn` зелёный;
- `python3 tools/check_localization.py` без ошибок.

## 8. Критерии приёмки

- В городе доступна вкладка/кнопка «Лавка».
- Сессия запускается, выкладка и цены работают.
- Покупатели приходят по числу `customerVisits`, исходы логируются.
- Деньги и инвентарь меняются корректно.
- Сохранение/загрузка в середине сессии не ломается.
- Все тесты зелёные, локализация валидна.
- Ни один существующий сценарий (рынок, POI, сохранение, карта) не сломан.

## 9. Non-goals

См. `docs/shop_design.md`, раздел 6.
EOF
