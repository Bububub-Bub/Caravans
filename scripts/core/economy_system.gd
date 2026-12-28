extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const GoodDef := preload("res://scripts/data/good_def.gd")
const CityDef := preload("res://scripts/data/city_def.gd")

func _balance() -> Dictionary:
	return DataLoader.map_weights.get("balance", {})

func register_turnover(state: GameState, city: CityDef, amount: int) -> void:
	_register_turnover(state, city, amount)

func _spread() -> float:
	return float(_balance().get("trade_spread", 0.15))

func buy_price(good: GoodDef, city: CityDef, state: GameState) -> int:
	if good == null or city == null or state == null:
		return int(_balance().get("price_min", 1))
	var rep := int(state.reputation.get(city.faction, 0))
	var rep_buy := clampf(1.0 - 0.02 * rep, 0.7, 1.3)
	var price := float(good.base_price) * float(city.price_modifiers.get(good.id, 1.0))
	price *= city.buy_discount * (1.0 + _spread()) * rep_buy
	price *= StatusSystem.modifier(state, "buy_price")
	price *= state.price_mod(city.id, good.id)
	return maxi(int(_balance().get("price_min", 1)) + 1, roundi(price))

func sell_price(good: GoodDef, city: CityDef, state: GameState) -> int:
	if good == null or city == null or state == null:
		return int(_balance().get("price_min", 1))
	var rep := int(state.reputation.get(city.faction, 0))
	var rep_sell := clampf(1.0 + 0.02 * rep, 0.7, 1.3)
	var price := float(good.base_price) * float(city.price_modifiers.get(good.id, 1.0))
	price *= city.sell_bonus * (1.0 - _spread()) * rep_sell
	price *= StatusSystem.modifier(state, "sell_price")
	price *= state.price_mod(city.id, good.id)
	var floor_price := int(_balance().get("price_min", 1))
	var sell := maxi(floor_price, roundi(price))
	var buy := buy_price(good, city, state)
	return mini(sell, maxi(floor_price, buy - 1))

func can_buy(good_id: String, qty: int, city: CityDef, state: GameState) -> bool:
	if state == null or city == null or qty <= 0:
		return false
	var good: GoodDef = DataLoader.goods.get(good_id)
	if good == null or StatusSystem.blocks_good(state, good_id):
		return false
	var stock: Dictionary = state.merchant_stock.get(city.id, {})
	if int(stock.get(good_id, 0)) < qty:
		return false
	if state.inventory_count(good_id) <= 0 and state.inventory_free_slots() <= 0:
		return false
	if buy_price(good, city, state) * qty > state.money:
		return false
	var max_weight := int(_balance().get("max_weight", 0))
	if max_weight > 0 and state.inventory_total_weight() + good.weight * qty > max_weight:
		return false
	return true

func apply_buy(good_id: String, qty: int, city: CityDef, state: GameState) -> bool:
	if not can_buy(good_id, qty, city, state):
		return false
	var good: GoodDef = DataLoader.goods[good_id]
	var total := buy_price(good, city, state) * qty
	if not state.inventory_add(good_id, qty):
		return false
	state.merchant_stock[city.id][good_id] = int(state.merchant_stock[city.id][good_id]) - qty
	state.set_money(state.money - total)
	_register_turnover(state, city, total)
	EventBus.market_trade.emit(good_id, qty, true)
	return true

func can_sell(good_id: String, qty: int, city: CityDef, state: GameState) -> bool:
	if state == null or city == null or qty <= 0:
		return false
	if StatusSystem.blocks_good(state, good_id):
		return false
	return state.inventory_count(good_id) >= qty

func apply_sell(good_id: String, qty: int, city: CityDef, state: GameState) -> bool:
	if not can_sell(good_id, qty, city, state):
		return false
	var good: GoodDef = DataLoader.goods[good_id]
	var total := sell_price(good, city, state) * qty
	state.inventory_remove(good_id, qty)
	state.set_money(state.money + total)
	_register_turnover(state, city, total)
	EventBus.market_trade.emit(good_id, qty, false)
	return true

func add_reputation(state: GameState, faction_id: String, delta: int) -> void:
	if state == null or faction_id == "":
		return
	var lo := int(_balance().get("rep_min", -2))
	var hi := int(_balance().get("rep_max", 2))
	state.reputation[faction_id] = clampi(int(state.reputation.get(faction_id, 0)) + delta, lo, hi)

func _register_turnover(state: GameState, city: CityDef, amount: int) -> void:
	var threshold := int(_balance().get("rep_trade_threshold", 50))
	if threshold <= 0:
		return
	var key := "turnover:%s" % city.faction
	var acc := int(state.price_history.get(key, 0)) + amount
	while acc >= threshold:
		acc -= threshold
		add_reputation(state, city.faction, 1)
	state.price_history[key] = acc

func add_price_mod(state: GameState, city_id: String, good_id: String, value: float, duration: int) -> void:
	var key := "mod:%d" % state.rng_counter
	state.rng_counter += 1
	var entry: Array = state.price_history.get(key, [])
	entry.append({"cityId": city_id, "goodId": good_id, "op": "mul", "value": value, "remaining": duration})
	state.price_history[key] = entry
