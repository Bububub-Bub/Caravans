extends Node

const TradeSession := preload("res://scripts/core/trade_session.gd")

func open(state, city) -> RefCounted:
	var session = TradeSession.new()
	session.setup(state, city, _generate_stock(state, city))
	return session

func _generate_stock(state, city) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:stock" % [state.seed, city.id])
	var pool: Array = DataLoader.goods.keys()
	pool.sort()
	var stock: Dictionary = {}
	var picks := mini(pool.size(), rng.randi_range(3, 5))
	for _i in picks:
		if pool.is_empty():
			break
		var weights: Array = []
		var total := 0.0
		for gid in pool:
			var mod := float(city.price_modifiers.get(gid, 1.0))
			var w := 1.0 / maxf(0.3, mod)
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
		pool.remove_at(chosen)
		stock[gid] = rng.randi_range(3, 8)
	return stock
