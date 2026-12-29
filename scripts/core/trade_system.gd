extends Node

const TradeSession := preload("res://scripts/core/trade_session.gd")

const MAX_PER_GOOD := 8
const MAX_GOODS := 6

func open(state, city) -> RefCounted:
	if not state.merchant_stock.has(city.id):
		state.merchant_stock[city.id] = _generate_stock(state, city)
	var session = TradeSession.new()
	session.setup(state, city, state.merchant_stock[city.id])
	var draft: Dictionary = state.trade_draft
	if str(draft.get("cityId", "")) == city.id:
		var saved_give: Dictionary = draft.get("give", {})
		var saved_take: Dictionary = draft.get("take", {})
		for gid in saved_give:
			var count := mini(int(saved_give[gid]), state.inventory_count(gid))
			if count > 0:
				session.give[gid] = count
		for gid in saved_take:
			var count := mini(int(saved_take[gid]), session.stock_qty(gid))
			if count > 0:
				session.take[gid] = count
	return session

func remember(session) -> void:
	if session == null or session.state == null:
		return
	if session.is_empty():
		session.state.trade_draft = {}
	else:
		session.state.trade_draft = {
			"cityId": session.city.id,
			"give": session.give.duplicate(true),
			"take": session.take.duplicate(true),
		}
	Game.autosave()

## Создаёт склад, если его ещё нет. Повторный вызов склад не пополняет.
func ensure_stock_exists(state, city) -> void:
	if state == null or city == null:
		return
	if not state.merchant_stock.has(city.id):
		state.merchant_stock[city.id] = _generate_stock(state, city)

## Сток на приход в город: создаётся один раз, дальше только пополняется.
func ensure_stock(state, city) -> void:
	if not state.merchant_stock.has(city.id):
		state.merchant_stock[city.id] = _generate_stock(state, city)
		return
	_restock(state, city)

func _rng(state, city) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:%d" % [state.seed, city.id, state.rng_counter])
	state.rng_counter += 1
	return rng

func _generate_stock(state, city) -> Dictionary:
	var rng := _rng(state, city)
	var stock: Dictionary = {}
	var picks := rng.randi_range(3, 5)
	for _i in picks:
		_add_random_good(stock, city, rng)
	return stock

func _restock(state, city) -> void:
	var stock: Dictionary = state.merchant_stock[city.id]
	var rng := _rng(state, city)
	for gid in stock.keys():
		stock[gid] = mini(MAX_PER_GOOD, int(stock[gid]) + rng.randi_range(1, 3))
	if stock.size() < 3:
		_add_random_good(stock, city, rng)

func _add_random_good(stock: Dictionary, city, rng: RandomNumberGenerator) -> void:
	var pool: Array = []
	for gid in DataLoader.goods.keys():
		if not stock.has(gid) and stock.size() < MAX_GOODS:
			pool.append(gid)
	if pool.is_empty():
		return
	pool.sort()
	var weights: Array = []
	var total := 0.0
	for gid in pool:
		var w := 1.0 / maxf(0.3, float(city.price_modifiers.get(gid, 1.0)))
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	var acc := 0.0
	var chosen := 0
	for i in pool.size():
		acc += float(weights[i])
		if roll <= acc:
			chosen = i
			break
	var gid: String = pool[chosen]
	stock[gid] = rng.randi_range(3, 8)
