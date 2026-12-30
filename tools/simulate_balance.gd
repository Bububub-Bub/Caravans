extends SceneTree

const RUNS_COUNT := 500

# Autoload-узлы
var game: Node
var data_loader: Node
var economy: Node
var status_sys: Node
var cond_parser: Node
var save_sys: Node

# Локальный учёт цены закупки в рамках одного забега: { goodId: total_spent_for_current_stack }
var stack_cost: Dictionary = {}
var knowledge_mode := "global"

# Статистика прогонов
var stats := {
	"win": 0,
	"neutral": 0,
	"bankrupt": 0,
	"errors": 0,
	"total_gold": 0,
	"max_gold": -999999,
	"min_gold": 999999,
	"total_steps": 0,
	"goods_bought": {},
	"goods_sold": {},
	"goods_profit": {},
	"poi_visits": {},
	"city_visits": {},
	"end_statuses": {}
}

func _init() -> void:
	await process_frame
	
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--knowledge="):
			knowledge_mode = arg.trim_prefix("--knowledge=")
	if knowledge_mode != "local":
		knowledge_mode = "global"

	game = root.get_node_or_null("/root/Game")
	data_loader = root.get_node_or_null("/root/DataLoader")
	economy = root.get_node_or_null("/root/EconomySystem")
	status_sys = root.get_node_or_null("/root/StatusSystem")
	cond_parser = root.get_node_or_null("/root/ConditionParser")
	save_sys = root.get_node_or_null("/root/SaveSystem")
	
	if game == null or data_loader == null or economy == null:
		push_error("Не найдены обязательные Autoload-узлы в /root")
		quit(1)
		return

	var target_money: int = int(data_loader.map_weights.get("balance", {}).get("target_money", 300))
	print("=== Запуск симуляции баланса Caravans (%d забегов, цель: %d монет) ===" % [RUNS_COUNT, target_money])
	var start_ms := Time.get_ticks_msec()
	
	for i in range(RUNS_COUNT):
		_run_single_simulation(1000 + i, target_money)
		
	save_sys.clear()
	game.state = null
	game.graph = null
	
	var elapsed := (Time.get_ticks_msec() - start_ms) / 1000.0
	_print_report(elapsed, target_money)
	quit(0)

func _run_single_simulation(seed_val: int, target_money: int) -> void:
	seed(seed_val)
	stack_cost.clear()
	
	if not game.new_game(seed_val):
		stats.errors += 1
		return
		
	var state = game.state
	var graph = game.graph
	var steps := 0
	
	while not state.ended and steps < 50:
		steps += 1
		
		if not state.node_active:
			var available: Array = graph.get_available_nodes(state.current_node_id)
			if available.is_empty():
				stats.errors += 1
				break
			var next_node = _pick_next_node(available, state)
			game.move_to(next_node.id)
			if state.ended:
				break
		
		var current_node = graph.get_node_by_id(state.current_node_id)
		if current_node == null:
			stats.errors += 1
			break
			
		if current_node.node_type == "city":
			var final_node = graph.get_final_node()
			var is_final: bool = (final_node != null and final_node.id == current_node.id)
			_play_city_turn(current_node.ref_id, state, is_final)
		elif current_node.node_type == "poi":
			_play_poi_turn(current_node.ref_id, state)
			
		game.leave_node()
		
	if steps >= 50 and not state.ended:
		stats.errors += 1
		return
		
	stats.total_steps += steps
	_record_outcome(state, target_money)

func _pick_next_node(available: Array, state) -> Variant:
	# Если телега заполнена хотя бы наполовину или мало денег на торговлю — бот стремится в город
	var need_city: bool = state.inventory_total_weight() >= 12 or state.money < 30
	if need_city:
		for n in available:
			if n.node_type == "city" and randf() < 0.85:
				return n
	return available[randi() % available.size()]

func _play_city_turn(city_id: String, state, is_final: bool) -> void:
	stats.city_visits[city_id] = stats.city_visits.get(city_id, 0) + 1
	var city = data_loader.cities.get(city_id)
	if city == null:
		return
		
	# 1. Снимаем дебаффы отдыхом, если хватает денег
	if game.can_rest(city_id) and state.money >= 25:
		game.rest(city_id)
		
	# 2. Иногда покупаем слухи
	if city.rumors.size() > 0 and state.money >= 50 and randf() < 0.2:
		game.buy_rumor(city_id, randi() % city.rumors.size())
		
	# 3. Продажа товаров из инвентаря (ключ в слоте — "goodId")
	var inv_copy: Array = state.inventory.duplicate(true)
	for slot in inv_copy:
		var good_id: String = str(slot.get("goodId", ""))
		var qty: int = int(slot.get("qty", 0))
		if good_id == "" or qty <= 0 or not data_loader.goods.has(good_id):
			continue
			
		var good = data_loader.goods[good_id]
		var s_price: int = economy.sell_price(good, city, state)
		
		# Средняя цена, по которой бот купил этот товар (если товар получен из события POI — считаем себестоимость 0)
		var total_spent: int = int(stack_cost.get(good_id, 0))
		var avg_buy: float = float(total_spent) / float(qty) if total_spent > 0 else 0.0
		
		# В финальном городе продаём всё; в промежуточном — если выходим в плюс (или хотя бы в 95% от закупки)
		if is_final or s_price > avg_buy or (avg_buy == 0.0 and s_price >= int(good.base_price * 0.8)):
			var sold_qty := 0
			for _q in range(qty):
				if economy.can_sell(good_id, 1, city, state):
					if economy.apply_sell(good_id, 1, city, state):
						sold_qty += 1
						stats.goods_sold[good_id] = stats.goods_sold.get(good_id, 0) + 1
						var unit_cost := roundi(avg_buy)
						stats.goods_profit[good_id] = stats.goods_profit.get(good_id, 0) + (s_price - unit_cost)
				else:
					break
			# Обновляем остаток затрат на стек
			if sold_qty >= qty:
				stack_cost.erase(good_id)
			elif sold_qty > 0 and total_spent > 0:
				stack_cost[good_id] = maxi(0, total_spent - roundi(avg_buy * sold_qty))
					
	# 4. Закупка выгодных товаров (если это не финальный город)
	if not is_final:
		_buy_profitable_goods(city, state)

func _buy_profitable_goods(city, state) -> void:
	var stock: Dictionary = state.merchant_stock.get(city.id, {})
	var candidates: Array = []
	
	for good_id in stock.keys():
		var available_qty: int = int(stock[good_id])
		if available_qty <= 0 or not data_loader.goods.has(good_id):
			continue
		var good = data_loader.goods[good_id]
		var b_price: int = economy.buy_price(good, city, state)
		if b_price <= 0:
			continue
		var best_sell: int = _best_sell_price(good_id, city, state)
		if float(best_sell) < float(b_price) * 1.15:
			continue
		# Оцениваем потенциальную маржу на единицу веса: float(best_sell - b_price) / float(maxi(1, good.weight))
		var margin_per_weight := float(best_sell - b_price) / float(maxi(1, good.weight))
		candidates.append({
			"good_id": good_id,
			"score": margin_per_weight,
			"price": b_price,
			"qty": available_qty
		})
		
	# Сортируем по потенциальной прибыли на единицу грузоподъёмности
	candidates.sort_custom(func(a, b): return a.score > b.score)
	
	for item in candidates:
		for _i in range(item.qty):
			if economy.can_buy(item.good_id, 1, city, state):
				var paid: int = economy.buy_price(data_loader.goods[item.good_id], city, state)
				if economy.apply_buy(item.good_id, 1, city, state):
					stats.goods_bought[item.good_id] = stats.goods_bought.get(item.good_id, 0) + 1
					stack_cost[item.good_id] = int(stack_cost.get(item.good_id, 0)) + paid
				else:
					break
			else:
				break

func _play_poi_turn(poi_id: String, state) -> void:
	stats.poi_visits[poi_id] = stats.poi_visits.get(poi_id, 0) + 1
	var poi = data_loader.pois.get(poi_id)
	if poi == null:
		return
		
	var valid_choices: Array = []
	for choice in poi.choices:
		if cond_parser.evaluate(choice.condition, state):
			valid_choices.append(choice)
			
	if valid_choices.is_empty():
		return
		
	var picked = valid_choices[randi() % valid_choices.size()]
	game.choose_poi(picked)

func _record_outcome(state, target_money: int) -> void:
	var m: int = state.money
	stats.total_gold += m
	stats.max_gold = maxi(stats.max_gold, m)
	stats.min_gold = mini(stats.min_gold, m)
	
	for st in state.statuses:
		var sid := str(st.get("id", "unknown"))
		stats.end_statuses[sid] = stats.end_statuses.get(sid, 0) + 1
	
	if game.is_bankrupt():
		stats.bankrupt += 1
	elif m >= target_money:
		stats.win += 1
	else:
		stats.neutral += 1

func _print_report(elapsed: float, target_money: int) -> void:
	print("\n================ ОТЧЁТ СИМУЛЯЦИИ (%.2f сек) ================" % elapsed)
	print("Режим знания: %s" % knowledge_mode)
	print("Побед (>= %d монет): %d (%.1f%%)" % [target_money, stats.win, (stats.win * 100.0) / RUNS_COUNT])
	print("Нейтральный финал:   %d (%.1f%%)" % [stats.neutral, (stats.neutral * 100.0) / RUNS_COUNT])
	print("Банкротств:          %d (%.1f%%)" % [stats.bankrupt, (stats.bankrupt * 100.0) / RUNS_COUNT])
	print("Ошибок / софтлоков:  %d" % stats.errors)
	print("Среднее золото:      %.1f (Мин: %d / Макс: %d)" % [float(stats.total_gold) / RUNS_COUNT, stats.min_gold, stats.max_gold])
	print("Средняя длина пути:  %.1f узлов" % [float(stats.total_steps) / RUNS_COUNT])
	
	print("\n--- Статистика по товарам (куплено / продано / чистая прибыль) ---")
	for good_id in data_loader.goods.keys():
		var bought: int = stats.goods_bought.get(good_id, 0)
		var sold: int = stats.goods_sold.get(good_id, 0)
		var profit: int = stats.goods_profit.get(good_id, 0)
		var avg_per_unit := float(profit) / float(sold) if sold > 0 else 0.0
		print("  %-15s | куплено: %4d | продано: %4d | прибыль: %+6d (%.1f/шт)" % [good_id, bought, sold, profit, avg_per_unit])
		
	print("\n--- Посещаемость городов ---")
	for cid in stats.city_visits:
		print("  %-18s : %d раз" % [cid, stats.city_visits[cid]])
	print("===============================================================")
	print("\n--- Посещаемость POI ---")
	for pid in stats.poi_visits:
		print("  %-18s : %d раз" % [pid, stats.poi_visits[pid]])

func _best_sell_price(good_id: String, city, state) -> int:
	var good = data_loader.goods.get(good_id)
	if good == null:
		return 0
	if knowledge_mode == "global":
		var best: int = 0
		for other in data_loader.cities.values():
			best = maxi(best, economy.sell_price(good, other, state))
		return best
	# Режим local: игрок видит свой город, слухи и базовую цену как ориентир.
	var known: int = economy.sell_price(good, city, state)
	known = maxi(known, int(float(good.base_price) * 0.92))
	for key in state.rumors_bought:
		var city_id: String = str(key).split(":")[0]
		var rumored = data_loader.cities.get(city_id)
		if rumored == null:
			continue
		known = maxi(known, economy.sell_price(good, rumored, state))
	return known
