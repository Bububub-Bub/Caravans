extends Node
## Глобальная шина сигналов (ТЗ §9.3). Единственный канал межсистемных событий.

signal node_selected(node_id: String)
signal node_resolved(node_id: String, result: Dictionary)
signal city_entered(city_id: String)
signal poi_entered(poi_id: String)
signal market_trade(good_id: String, qty: int, is_buy: bool)
signal money_changed(new_value: int)
signal inventory_changed()
signal status_added(status_id: String)
signal status_expired(status_id: String)
signal lore_unlocked(lore_id: String)
signal act_finished(summary: Dictionary)
signal game_over(reason: String)