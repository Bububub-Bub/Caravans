# API: core-классы и системы

Классы данных и состояния подключаются через `preload` в константу, создаются `new()`,
наполняются `apply_dict()`. Статики нет.

## GameState
Поля: `seed`, `act`, `money`, `start_money`, `inventory[]`, `inventory_capacity`,
`reputation{}`, `statuses[]`, `lore_discovered[]`, `current_node_id`, `visited_nodes[]`,
`price_history{}`, `rng_counter`, `merchant_stock{}`, `rumors_bought[]`, флаги туториала.

Методы: `inventory_add/remove/count/free_slots/total_weight`, `set_money`, `price_mod`,
`to_dict`, `apply_dict`.

Ограничения: слот = один `goodId`, слотов 12, вес ≤ 30. `inventory_add` слотов не проверяет
вес — вес проверяет вызывающая система.

`price_mod(city, good)` перемножает записи `price_history` с `op: mul`.
Нечисловые значения в `price_history` (счётчики оборота) пропускаются.

## EconomySystem
Цена покупки: `basePrice × priceModifiers × buyDiscount × (1 + trade_spread) × repBuy × status × price_mod`,
пол не ниже `price_min`. Цена продажи симметрична, плюс страховка `sell ≤ buy − 1`.
Инвариант: в одном городе `sell_price < buy_price`.

## TradeSession
`setup(state, city, stock)`, `add_give/remove_give/add_take/remove_take`,
`player_value`, `merchant_value`, `balance`, `weight_after`, `slots_after`, `check`, `accept`.

`check()` возвращает `""` или ключ: `MSG_TRADE_EMPTY`, `MSG_TRADE_MONEY`,
`MSG_TRADE_WEIGHT`, `MSG_TRADE_SLOTS`, `MSG_BLOCKED`. Порядок проверок фиксирован.
`accept()` вызывает `check()` и без `""` не проводит сделку.

## ConditionParser
Сравнения `>= <= > < == !=`, `and` / `or` / `not`, скобки, литералы `true` / `false`,
`money`, `has_good("id")`, `status("id")`, `reputation("faction")`.
Пустое условие истинно, битое — ложно с предупреждением.

## EffectExecutor
Типы: `money`, `inventory_add`, `inventory_remove`, `inventory_loss_random`,
`status_add`, `status_remove`, `lore_unlock`, `reputation`, `price_mod`, `random`, `choice`.
RNG детерминирован парой `(seed, rng_counter)`; бросок увеличивает счётчик.
`poi_risk` умножает вес рискованных веток.

## LoreSystem
`unlock` возвращает `false` на повторе, `get_by_category` отдаёт открытое.

## MapGraph / MapNode
`get_available_nodes`, `get_next_nodes`, `get_parents`, `get_final_node`, `mark_visited`,
`validate(config) -> Array[String]`, `min_on_paths(type)`, `to_dict`, `apply_dict`.
