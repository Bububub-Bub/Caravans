extends RefCounted

const CityDef := preload("res://scripts/data/city_def.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const GoodDef := preload("res://scripts/data/good_def.gd")

var city: CityDef
var state: GameState
var stock: Dictionary = {}
var give: Dictionary = {}
var take: Dictionary = {}

func setup(p_state: GameState, p_city: CityDef, p_stock: Dictionary) -> void:
	state = p_state
	city = p_city
	stock = p_stock
	give.clear()
	take.clear()

func stock_qty(gid: String) -> int:
	return int(stock.get(gid, 0))

func give_qty(gid: String) -> int:
	return int(give.get(gid, 0))

func take_qty(gid: String) -> int:
	return int(take.get(gid, 0))

func add_give(gid: String) -> bool:
	if state.inventory_count(gid) - give_qty(gid) <= 0:
		return false
	give[gid] = give_qty(gid) + 1
	return true

func remove_give(gid: String) -> bool:
	if give_qty(gid) <= 0:
		return false
	give[gid] = give_qty(gid) - 1
	if give_qty(gid) == 0:
		give.erase(gid)
	return true

func add_take(gid: String) -> bool:
	if stock_qty(gid) - take_qty(gid) <= 0:
		return false
	take[gid] = take_qty(gid) + 1
	return true

func remove_take(gid: String) -> bool:
	if take_qty(gid) <= 0:
		return false
	take[gid] = take_qty(gid) - 1
	if take_qty(gid) == 0:
		take.erase(gid)
	return true

func player_value() -> int:
	var total := 0
	for gid in give.keys():
		var good: GoodDef = DataLoader.goods.get(gid)
		if good != null:
			total += EconomySystem.sell_price(good, city, state) * int(give[gid])
	return total

func merchant_value() -> int:
	var total := 0
	for gid in take.keys():
		var good: GoodDef = DataLoader.goods.get(gid)
		if good != null:
			total += EconomySystem.buy_price(good, city, state) * int(take[gid])
	return total

func balance() -> int:
	return merchant_value() - player_value()

func is_empty() -> bool:
	return give.is_empty() and take.is_empty()

func weight_after() -> int:
	var weight := state.inventory_total_weight()
	for gid in give.keys():
		var good: GoodDef = DataLoader.goods.get(gid)
		if good != null:
			weight -= good.weight * int(give[gid])
	for gid in take.keys():
		var good: GoodDef = DataLoader.goods.get(gid)
		if good != null:
			weight += good.weight * int(take[gid])
	return weight

func slots_after() -> int:
	var ids: Dictionary = {}
	for slot in state.inventory:
		var gid := str(slot.get("goodId", ""))
		if state.inventory_count(gid) - give_qty(gid) > 0:
			ids[gid] = true
	for gid in take.keys():
		if take_qty(gid) > 0:
			ids[gid] = true
	return ids.size()

func check() -> String:
	if is_empty():
		return "MSG_TRADE_EMPTY"
	for side in [give, take]:
		for gid in side:
			var qty: Variant = side[gid]
			if not DataLoader.goods.has(gid):
				return "MSG_NO_GOOD"
			if (typeof(qty) != TYPE_INT and typeof(qty) != TYPE_FLOAT) or not is_finite(float(qty)):
				return "MSG_NO_GOOD"
			if float(qty) <= 0.0 or float(qty) != floor(float(qty)):
				return "MSG_NO_GOOD"
	if balance() > state.money:
		return "MSG_TRADE_MONEY"
	var max_weight := int(DataLoader.map_weights.get("balance", {}).get("max_weight", 0))
	if max_weight > 0 and weight_after() > max_weight:
		return "MSG_TRADE_WEIGHT"
	if slots_after() > state.inventory_capacity:
		return "MSG_TRADE_SLOTS"
	for side in [give, take]:
		for gid in side:
			if StatusSystem.blocks_good(state, gid):
				return "MSG_BLOCKED"
	for gid in give:
		if give_qty(gid) > state.inventory_count(gid):
			return "MSG_NO_GOOD"
	for gid in take:
		if take_qty(gid) > stock_qty(gid):
			return "MSG_TRADE_STOCK"
	return ""

func accept() -> bool:
	if check() != "":
		return false
	var paid := player_value()
	var received := merchant_value()
	var cost := received - paid

	for gid in give.keys():
		state.inventory_remove(gid, give_qty(gid))
	for gid in take.keys():
		var qty := take_qty(gid)
		state.inventory_add(gid, qty)
		stock[gid] = stock_qty(gid) - qty

	state.set_money(state.money - cost)
	EconomySystem.register_turnover(state, city, paid + received)
	EventBus.market_trade.emit("", 1, true)
	give.clear()
	take.clear()
	return true
