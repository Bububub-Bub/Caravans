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

## Возвращает ключ причины отказа или "" если сделка возможна.
func check() -> String:
	if is_empty():
		return "MSG_TRADE_EMPTY"
	if balance() > state.money:
		return "MSG_TRADE_MONEY"
	var max_weight := int(DataLoader.map_weights.get("balance", {}).get("max_weight", 0))
	if max_weight > 0 and weight_after() > max_weight:
		return "MSG_TRADE_WEIGHT"
	if slots_after() > state.inventory_capacity:
		return "MSG_TRADE_SLOTS"
	for gid in give.keys():
		if StatusSystem.blocks_good(state, gid):
			return "MSG_BLOCKED"
	for gid in take.keys():
		if StatusSystem.blocks_good(state, gid):
			return "MSG_BLOCKED"
	return ""

func accept() -> bool:
	if check() != "":
		return false
	var paid := 0
	for gid in give.keys():
		var qty := int(give[gid])
		paid += EconomySystem.sell_price(DataLoader.goods[gid], city, state) * qty
		state.inventory_remove(gid, qty)
	var cost := balance()
	for gid in take.keys():
		var qty := int(take[gid])
		state.inventory_add(gid, qty)
		stock[gid] = maxi(0, stock_qty(gid) - qty)
	state.set_money(state.money - cost)
	EconomySystem.register_turnover(state, city, paid + merchant_value())
	EventBus.market_trade.emit("", 1, true)
	give.clear()
	take.clear()
	return true
