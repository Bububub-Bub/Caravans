# API: core-системы

## GameState
Поля: `seed`, `act`, `money`, `inventory[]`, `reputation{}`, `statuses[]`,
`lore_discovered[]`, `current_node_id`, `visited_nodes[]`, `price_history{}`,
`rng_counter`, `merchant_stock{}`, флаги туториала.
Методы: `inventory_add/remove/count/free_slots/total_weight`, `price_mod`,
`to_dict`, `apply_dict` (устойчив к отсутствующим полям — база миграций).

## EconomySystem
`buy_price`, `sell_price`, `can_buy`, `can_sell`, `apply_buy`, `apply_sell`,
`add_reputation`, `add_price_mod`, `register_turnover`.
Инвариант: `sell_price < buy_price` в одном городе (спред `trade_spread`).

## TradeSession
`setup`, `add_give/remove_give/add_take/remove_take`, `player_value`,
`merchant_value`, `balance`, `weight_after`, `slots_after`, `check`, `accept`.
`check()` возвращает ключ причины отказа или `""`.

## ConditionParser
`evaluate(expr, state) -> bool`, `is_valid(expr) -> bool`.
Грамматика: сравнения, `and`/`or`/`not`, скобки, `money`, `has_good("id")`,
`status("id")`, `reputation("faction")`.

## EffectExecutor
`execute(effects, state) -> Dictionary`. Типы: money, inventory_*, status_*,
lore_unlock, reputation, price_mod, random, choice. RNG детерминирован парой
`(seed, rngCounter)`.

## LoreSystem
`unlock`, `is_unlocked`, `get_by_category`.