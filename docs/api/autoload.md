# API: слой автозагрузок

Все модули — синглтоны, доступ по имени. `class_name` и `static` в проекте не используются.

Порядок в `project.godot` значим и меняется только вместе с тестами:
`EventBus` → `ConditionParser` → `DataValidator` → `DataLoader` → системы → `SaveSystem` → `Game` → `Router` → `UiKit`.
Валидатору нужен парсер условий, загрузчику — валидатор. Нарушение порядка даёт `Nil` на старте.

Системы не обращаются к узлам UI. Всё, что нужно показать, идёт через `EventBus`.

## EventBus
| Сигнал | Аргументы | Когда |
|---|---|---|
| node_selected | node_id: String | выбран узел |
| node_resolved | node_id: String, result: Dictionary | узел разрешён |
| city_entered | city_id: String | вход в город |
| poi_entered | poi_id: String | вход в POI |
| market_trade | good_id: String, qty: int, is_buy: bool | сделка |
| money_changed | value: int | изменение денег |
| inventory_changed | — | изменение инвентаря |
| status_added / status_expired | status_id: String | статус наложен/снят |
| lore_unlocked | lore_id: String | открыт лор |
| act_finished | summary: Dictionary | акт завершён |
| game_over | reason: String | поражение |

## ConditionParser
`evaluate(expr, state) -> bool`, `is_valid(expr) -> bool`. Грамматика в `core.md`.

## DataValidator
`validate_all(data) -> Array[String]`. `data` — срез: `goods`, `cities`, `pois`,
`statuses`, `lore`, `schemas`, `map_weights`. Пустой массив — данные годны.

## DataLoader
`load_all()`, `faction_name(faction_id) -> String`, поля `goods`, `cities`, `pois`,
`statuses`, `lore`, `map_weights`, `schemas`. Валидирует данные в `_ready`.
`faction_name` возвращает отображаемое имя фракции, при отсутствии — сам id.

## StatusSystem
`add(state, status_id, duration)`, `remove`, `has`, `tick(state) -> Array[String]`,
`modifier(state, target) -> float`, `blocks_good`, `debuffs`.

## EconomySystem
`buy_price`, `sell_price`, `can_buy`, `can_sell`, `apply_buy`, `apply_sell`,
`add_reputation`, `add_price_mod`, `register_turnover`. Внутренний API, экран его не вызывает.

## TradeSystem
`open(state, city) -> TradeSession`, `ensure_stock(state, city)`. Склад живёт в `state.merchant_stock`.

## LoreSystem
`unlock(state, lore_id) -> bool`, `is_unlocked`, `get_by_category`.

## EffectExecutor
`execute(effects, state) -> Dictionary`.

## NodeResolver
`resolve(node, state) -> Dictionary` с полями `node_type`, `ref_id`, `result_text`.

## MapGenerator
`generate(seed, config) -> MapGraph`. При провале 60 попыток возвращает `null` и пишет ошибку.

## SaveSystem
`save(state, graph) -> bool`, `load_save() -> Dictionary`, `has_save()`, `clear()`.
Запись атомарная: `.tmp` → проверка → `.bak` → переименование. Миграции по `save_version`.

## Game
`new_game(seed)`, `continue_game() -> bool`, `move_to(node_id)`, `leave_node()`.
Держит `state` и `graph`, автосейв после перехода.

## Router
`register(name, scene)`, `push(name, params)`, `pop()`, `replace(name, params)`.
Параметры экран получает в `setup(params)`.

## UiKit
Тема, цвета, `screen`, `title`, `label(text, color, size, wrap)`, `button`,
`good_icon`, `node_icon`, `status_icon`, `toast`. `label` по умолчанию без переноса.
