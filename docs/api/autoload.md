# API: слой автозагрузок

Все модули — синглтоны, доступ по имени, без preload. Порядок в `project.godot` значим:
`ConditionParser` → `DataValidator` → `DataLoader` → остальные.

## EventBus
Шина сигналов. Единственный канал межсистемных событий.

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

## Game
`new_game(seed)`, `continue_game() -> bool`, `move_to(node_id)`, `leave_node()`.
Держит `state: GameState` и `graph: MapGraph`. Автосейв после каждого перехода.

## Router
`register(name, scene)`, `push(name, params)`, `pop()`, `replace(name, params)`.
Экран получает параметры через `setup(params)`.

## SaveSystem
`save(state, graph) -> bool`, `load_save() -> Dictionary`, `has_save() -> bool`, `clear()`.
Атомарная запись через `.tmp` + `.bak`, миграции по `save_version`.