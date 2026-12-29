extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const MapGraph := preload("res://scripts/core/map_graph.gd")
const GoodDef := preload("res://scripts/data/good_def.gd")
const CityDef := preload("res://scripts/data/city_def.gd")
const PoiDef := preload("res://scripts/data/poi_def.gd")
const StatusDef := preload("res://scripts/data/status_def.gd")
const LoreDef := preload("res://scripts/data/lore_def.gd")
const ChoiceDef := preload("res://scripts/data/choice_def.gd")
const EffectExecutorScript := preload("res://scripts/core/effect_executor.gd")
const TradeSession := preload("res://scripts/core/trade_session.gd")
const REQUIRED_SCHEMA := 2

var _failures: int = 0
var _checks: int = 0

func _ready() -> void:
	_suite_data_defs()
	_suite_data_loader()
	_suite_loc()
	_suite_validator()
	_suite_schema()
	_suite_save_v2()
	_suite_condition_parser()
	_suite_inventory()
	_suite_economy()
	_suite_trade()
	_suite_status()
	_suite_effects()
	_suite_guard()
	_suite_price_mod()
	_suite_effect_limits()
	_suite_lore()
	_suite_map()
	_suite_save()
	preload("res://tests/regression_tests.gd").new().run(self)
	print("\nПроверок: %d, провалов: %d" % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		print("FAIL: %s" % message)

func _bundle() -> Dictionary:
	return {"goods": DataLoader.goods, "cities": DataLoader.cities, "pois": DataLoader.pois,
		"statuses": DataLoader.statuses, "lore": DataLoader.lore, "map_weights": DataLoader.map_weights}

func _suite_data_defs() -> void:
	var good = GoodDef.new()
	good.apply_dict({"id": "x", "name": "X", "basePrice": 12, "weight": 2, "category": "bulk", "illegal": true, "tags": ["a"]})
	_check(good.base_price == 12 and good.illegal and good.tags.size() == 1, "GoodDef.apply_dict")
	var city = CityDef.new()
	city.apply_dict({"id": "c", "name": "C", "faction": "f", "priceModifiers": {"x": 0.5}, "buyDiscount": 0.9, "sellBonus": 1.1, "rumors": ["r"], "loreFragmentIds": ["l"]})
	_check(city.price_modifiers.get("x") == 0.5 and city.rumors.size() == 1, "CityDef.apply_dict")
	var poi = PoiDef.new()
	poi.apply_dict({"id": "p", "subtype": "ruins", "title": "T", "text": "t", "loreFragmentId": "l", "choices": [{"id": "a", "condition": "true", "effects": [{"type": "random", "branches": []}], "resultText": "r"}]})
	_check(poi.choices.size() == 1 and poi.choices[0].effects.size() == 1, "PoiDef.apply_dict")
	var status = StatusDef.new()
	status.apply_dict({"id": "s", "name": "S", "kind": "buff", "duration": 2, "durationType": "moves", "modifiers": [{"target": "poi_risk", "op": "mul", "value": 0.5}], "description": "d"})
	_check(status.duration == 2 and status.modifiers.size() == 1, "StatusDef.apply_dict")
	var lore = LoreDef.new()
	lore.apply_dict({"id": "l", "title": "T", "category": "history", "text": "t"})
	_check(lore.category == "history", "LoreDef.apply_dict")

func _suite_data_loader() -> void:
	_check(DataLoader.goods.size() == 10, "10 товаров загружено")
	_check(DataLoader.cities.size() == 3, "3 города загружено")
	_check(DataLoader.pois.size() >= 10, ">=10 POI загружено")
	_check(DataLoader.statuses.size() == 7, "7 статусов загружено")
	_check(DataLoader.lore.size() == 15, "15 фрагментов лора загружено")

func _suite_loc() -> void:
	var test = preload("res://tests/loc_test.gd").new()
	test.run(self)
	test.free()

func _suite_validator() -> void:
	_check(DataValidator.validate_all(_bundle()).is_empty(), "валидатор на текущих данных без ошибок")
	var poi = PoiDef.new()
	poi.id = "bad_poi"
	poi.lore_fragment_id = "nope"
	var choice = ChoiceDef.new()
	choice.condition = "money >>> 5"
	choice.effects.append({"type": "nonsense"})
	poi.choices.append(choice)
	DataLoader.pois["bad_poi"] = poi
	_check(not DataValidator.validate_all(_bundle()).is_empty(), "валидатор ловит битые данные")
	DataLoader.pois.erase("bad_poi")

func _suite_condition_parser() -> void:
	var state := GameState.new()
	state.money = 100
	state.reputation = {"f": 1}
	state.inventory_add("grain", 2)
	_check(ConditionParser.evaluate("true", state), "true")
	_check(not ConditionParser.evaluate("false", state), "false")
	_check(ConditionParser.evaluate("money >= 100", state), "money >=")
	_check(not ConditionParser.evaluate("money < 100", state), "money <")
	_check(ConditionParser.evaluate("has_good(\"grain\")", state), "has_good")
	_check(ConditionParser.evaluate("not has_good(\"salt\")", state), "not has_good")
	_check(ConditionParser.evaluate("reputation(\"f\") >= 1", state), "reputation")
	_check(ConditionParser.evaluate("money >= 50 and has_good(\"grain\")", state), "and")
	_check(ConditionParser.evaluate("money < 50 or has_good(\"grain\")", state), "or")
	_check(ConditionParser.evaluate("(money >= 10 and (money < 500 or false))", state), "вложенность")
	_check(not ConditionParser.evaluate("money >>> 5", state), "битое выражение → false")
	_check(ConditionParser.is_valid("money >= 20"), "is_valid true")
	_check(not ConditionParser.is_valid("money >>> 5"), "is_valid false")
	_check(not ConditionParser.is_valid("-"), "is_valid('-') false")
	_check(not ConditionParser.evaluate("-", state), "evaluate('-') false")
	_check(ConditionParser.is_valid("money >= -5"), "отрицательное число валидно")
	StatusSystem.add(state, "safe_passage", 1)
	_check(ConditionParser.evaluate("status(\"safe_passage\")", state), "status()")

func _suite_inventory() -> void:
	var state := GameState.new()
	state.inventory_capacity = 2
	_check(state.inventory_add("grain", 3), "добавление")
	_check(state.inventory_add("grain", 2), "стак")
	_check(state.inventory_count("grain") == 5, "счётчик")
	_check(state.inventory_free_slots() == 1, "свободные слоты")
	_check(state.inventory_add("salt", 1), "второй слот")
	_check(not state.inventory_add("iron", 1), "нет слотов")
	_check(state.inventory_remove("grain", 5), "удаление стака")
	_check(state.inventory_count("grain") == 0, "стак пуст")
	_check(state.inventory_total_weight() == 1, "вес")

func _suite_economy() -> void:
	var state := GameState.new()
	state.money = 100
	var city = DataLoader.cities["city_ironford"]
	var pricey = DataLoader.goods["relic"]
	var base := EconomySystem.buy_price(pricey, city, state)
	_check(base > 100, "дорогой товар стоит больше 100")
	state.reputation[city.faction] = 2
	_check(EconomySystem.buy_price(pricey, city, state) < base, "репутация снижает цену покупки")
	state.reputation[city.faction] = -2
	_check(EconomySystem.buy_price(pricey, city, state) > base, "недоверие повышает цену покупки")
	state.reputation[city.faction] = 0

	var good = DataLoader.goods["grain"]
	_check(not EconomySystem.can_buy("relic", 5, city, state), "не хватает монет")
	state.merchant_stock[city.id] = {"grain": 8}
	_check(EconomySystem.can_buy("grain", 1, city, state), "покупка возможна")
	_check(EconomySystem.apply_buy("grain", 3, city, state), "apply_buy")
	_check(state.money < 100 and state.inventory_count("grain") == 3, "покупка применена")
	var money_after := state.money
	_check(EconomySystem.apply_sell("grain", 3, city, state), "apply_sell")
	_check(state.money > money_after and state.inventory_count("grain") == 0, "продажа применена")

	EconomySystem.add_reputation(state, city.faction, 5)
	_check(state.reputation[city.faction] == 2, "клэмп репутации сверху")
	EconomySystem.add_reputation(state, city.faction, -9)
	_check(state.reputation[city.faction] == -2, "клэмп репутации снизу")

	var spread_ok := true
	var probe := GameState.new()
	probe.money = 100000
	for probe_city in DataLoader.cities.values():
		for probe_gid in DataLoader.goods.keys():
			var probe_good = DataLoader.goods[probe_gid]
			if EconomySystem.sell_price(probe_good, probe_city, probe) >= EconomySystem.buy_price(probe_good, probe_city, probe):
				spread_ok = false
	_check(spread_ok, "в одном городе продажа дешевле покупки")

	_check(EconomySystem.sell_price(DataLoader.goods["grain"], DataLoader.cities["city_saltport"], probe)
		> EconomySystem.buy_price(DataLoader.goods["grain"], DataLoader.cities["city_ironford"], probe),
		"межгородская вилка сохранилась")

	EconomySystem.add_price_mod(state, city.id, "grain", 0.5, 2)
	_check(is_equal_approx(state.price_mod(city.id, "grain"), 0.5), "price_mod работает")
	state.price_history["turnover:x"] = 12
	_check(is_equal_approx(state.price_mod(city.id, "grain"), 0.5), "price_mod не падает на счётчике")
	_check(good.base_price == 10, "цена зерна из данных")

func _suite_status() -> void:
	var state := GameState.new()
	StatusSystem.add(state, "safe_passage", 2)
	_check(StatusSystem.has(state, "safe_passage"), "статус наложен")
	_check(is_equal_approx(StatusSystem.modifier(state, "poi_risk"), 0.5), "модификатор 0.5")
	StatusSystem.add(state, "safe_passage", 2)
	_check(is_equal_approx(StatusSystem.modifier(state, "poi_risk"), 0.5), "повтор не дублирует")
	StatusSystem.tick(state)
	StatusSystem.tick(state)
	_check(not StatusSystem.has(state, "safe_passage"), "статус истёк")
	_check(is_equal_approx(StatusSystem.modifier(state, "poi_risk"), 1.0), "нет статусов → 1.0")
	StatusSystem.add(state, "quarantine", 2)
	_check(StatusSystem.blocks_good(state, "spice"), "карантин блокирует товар")
	_check(not StatusSystem.blocks_good(state, "grain"), "карантин не трогает прочее")
	StatusSystem.remove(state, "quarantine")
	_check(not StatusSystem.has(state, "quarantine"), "статус снят")

func _suite_effects() -> void:
	var state := GameState.new()
	state.money = 100
	state.inventory_add("grain", 2)
	var result := EffectExecutor.execute([
		{"type": "money", "delta": -20},
		{"type": "status_add", "statusId": "blessed", "duration": 2},
		{"type": "lore_unlock", "loreFragmentId": "lore_bandits_1"},
		{"type": "reputation", "factionId": "guild_merchants", "delta": 1},
	], state)
	_check(state.money == 80, "эффект money")
	_check(StatusSystem.has(state, "blessed"), "эффект status_add")
	_check(state.lore_discovered.has("lore_bandits_1"), "эффект lore_unlock")
	_check(int(state.reputation.get("guild_merchants", 0)) == 1, "эффект reputation")
	_check(result["lore_unlocked"].size() == 1, "lore в результате")

	var risky := {"type": "random", "branches": [
		{"weight": 100, "effects": [{"type": "money", "delta": -10}], "resultText": "плохо"},
		{"weight": 1, "effects": [{"type": "money", "delta": 10}], "resultText": "хорошо"}]}
	var a := GameState.new()
	a.seed = 42
	a.money = 100
	var b := GameState.new()
	b.seed = 42
	b.money = 100
	EffectExecutor.execute([risky], a)
	EffectExecutor.execute([risky], b)
	_check(a.money == b.money, "random детерминирован по seed")

	var safe := GameState.new()
	safe.seed = 42
	safe.money = 100
	StatusSystem.add(safe, "safe_passage", 2)
	var plain := GameState.new()
	plain.seed = 42
	plain.money = 100
	var safe_losses := 0
	var plain_losses := 0
	for i in 200:
		safe.rng_counter = i
		plain.rng_counter = i
		var s := safe.money
		var p := plain.money
		EffectExecutor.execute([risky], safe)
		EffectExecutor.execute([risky], plain)
		if safe.money < s:
			safe_losses += 1
		if plain.money < p:
			plain_losses += 1
	_check(safe_losses <= plain_losses, "safe_passage снижает риск")

func _suite_lore() -> void:
	var state := GameState.new()
	_check(LoreSystem.unlock(state, "lore_bandits_1"), "первое открытие")
	_check(not LoreSystem.unlock(state, "lore_bandits_1"), "повтор не считается")
	_check(LoreSystem.is_unlocked(state, "lore_bandits_1"), "is_unlocked")
	_check(LoreSystem.get_by_category(state, "factions").size() == 1, "get_by_category")

func _suite_map() -> void:
	var config := DataLoader.map_weights
	var a = MapGenerator.generate(777, config)
	var b = MapGenerator.generate(777, config)
	_check(a != null and b != null, "карта генерируется")
	if a == null or b == null:
		return
	_check(JSON.stringify(a.to_dict()) == JSON.stringify(b.to_dict()), "детерминизм по seed")
	_check(a.layers.size() == 20, "20 слоёв")
	_check(a.get_final_node().node_type == "city", "финал — город")
	var restored = MapGraph.new()
	restored.apply_dict(a.to_dict())
	_check(restored.nodes_by_id.size() == a.nodes_by_id.size(), "round-trip графа")
	var bad := 0
	for i in 100:
		var g = MapGenerator.generate(i, config)
		if g == null or not g.validate(config).is_empty():
			bad += 1
	_check(bad == 0, "100 seed'ов проходят валидацию")

	_check(not a.get_start_nodes().is_empty(), "есть стартовые узлы")
	_check(not a.get_available_nodes("").is_empty(), "стартовые узлы доступны")
	if not a.get_start_nodes().is_empty():
		var start = a.get_start_nodes()[0]
		var next := a.get_next_nodes(start.id)
		_check(next.size() >= 1, "у старта есть выход")
		_check(a.get_available_nodes(start.id).size() == next.size(), "доступны только соседи")

func _suite_save() -> void:
	var state := GameState.new()
	state.money = 321
	state.seed = 5
	state.inventory_add("salt", 2)
	state.lore_discovered.append("lore_bandits_1")
	var graph = MapGenerator.generate(5, DataLoader.map_weights)
	_check(graph != null, "граф для сейва")
	if graph == null:
		return
	_check(SaveSystem.save(state, graph), "запись сейва")
	var loaded := SaveSystem.load_save()
	_check(not loaded.is_empty(), "чтение сейва")
	if loaded.is_empty():
		return
	_check(int(loaded["state"].money) == 321, "восстановлены монеты")

	var orig_size: int = graph.nodes_by_id.size()
	var loaded_size: int = loaded["graph"].nodes_by_id.size()
	var orig_layers_sum := 0
	for layer in graph.layers:
		orig_layers_sum += layer.size()
	var loaded_layers_sum := 0
	for layer in loaded["graph"].layers:
		loaded_layers_sum += layer.size()

	if orig_size != loaded_size or orig_layers_sum != orig_size:
		print("SAVE/LOAD: orig nodes=%d layers_sum=%d | loaded nodes=%d layers_sum=%d"
		% [orig_size, orig_layers_sum, loaded_size, loaded_layers_sum])
		var orig_ids: Array = graph.nodes_by_id.keys()
		var loaded_ids: Array = loaded["graph"].nodes_by_id.keys()
		for nid in orig_ids:
			if not loaded_ids.has(nid):
				var n = graph.nodes_by_id[nid]
				print("LOST: %s (layer=%d idx=%d type=%s)" % [nid, n.layer, n.index_in_layer, n.node_type])
		for nid in loaded_ids:
			if not orig_ids.has(nid):
				print("EXTRA: %s" % nid)

	_check(loaded_size == orig_size, "восстановлен граф")

func _suite_trade() -> void:
	var city = DataLoader.cities["city_ironford"]
	var state := GameState.new()
	state.money = 1000
	state.inventory_add("grain", 5)
	state.inventory_add("spice", 1)

	var session = TradeSession.new()
	session.setup(state, city, {"salt": 4, "iron": 5})

	_check(session.is_empty(), "пустая сделка")
	_check(session.check() == "MSG_TRADE_EMPTY", "пустую сделку не принять")

	_check(session.add_give("grain"), "добавление к отдаче")
	_check(session.give_qty("grain") == 1, "счётчик отдачи")
	_check(session.remove_give("grain"), "снятие из отдачи")
	_check(session.give_qty("grain") == 0, "снятие обнуляет")
	_check(not session.remove_give("grain"), "из пустой отдачи не снять")

	_check(session.add_take("salt"), "добавление к получению")
	_check(session.take_qty("salt") == 1, "счётчик получения")
	_check(session.remove_take("salt"), "снятие из получения")
	_check(not session.remove_take("salt"), "из пустого получения не снять")

	for _i in 5:
		session.add_give("grain")
	_check(session.give_qty("grain") == 5, "отдаётся весь инвентарь")
	_check(not session.add_give("grain"), "сверх инвентаря не отдать")
	session.give.clear()

	for _i in 4:
		session.add_take("salt")
	_check(session.take_qty("salt") == 4, "берётся весь сток")
	_check(not session.add_take("salt"), "сверх стока не взять")
	session.take.clear()

	session.add_give("grain")
	session.add_take("iron")
	_check(session.player_value() > 0, "стоимость отдачи считается")
	_check(session.merchant_value() > 0, "стоимость получения считается")
	_check(session.balance() == session.merchant_value() - session.player_value(), "баланс корректен")
	session.give.clear()
	session.take.clear()

	state.money = 0
	session.add_take("iron")
	_check(session.check() == "MSG_TRADE_MONEY", "не хватает монет")
	state.money = 1000
	session.take.clear()

	var max_w := int(DataLoader.map_weights.get("balance", {}).get("max_weight", 30))
	var heaviest: GoodDef = null
	for g in DataLoader.goods.values():
		if heaviest == null or g.weight > heaviest.weight:
			heaviest = g
	if heaviest != null and heaviest.weight > 0 and max_w > 0:
		var heavy := GameState.new()
		heavy.money = 100000
		heavy.inventory_capacity = 99
		heavy.inventory_add(heaviest.id, int(ceil(float(max_w) / float(heaviest.weight))))
		var heavy_session = TradeSession.new()
		heavy_session.setup(heavy, city, {heaviest.id: 5})
		heavy_session.add_take(heaviest.id)
		_check(heavy_session.check() == "MSG_TRADE_WEIGHT", "перевес блокирует")
	else:
		_check(true, "перевес: подходящих товаров нет")

	var tight := GameState.new()
	tight.money = 10000
	tight.inventory_capacity = 1
	tight.inventory_add("grain", 1)
	var tight_session = TradeSession.new()
	tight_session.setup(tight, city, {"salt": 2})
	tight_session.add_take("salt")
	_check(tight_session.check() == "MSG_TRADE_SLOTS", "нехватка слотов блокирует")

	StatusSystem.add(state, "quarantine", 2)
	session.add_give("spice")
	_check(session.check() == "MSG_BLOCKED", "карантин блокирует сделку")
	session.give.clear()
	StatusSystem.remove(state, "quarantine")

	state.money = 1000
	session.add_give("grain")
	session.add_give("grain")
	session.add_take("salt")
	var expected: int = session.balance()
	_check(session.check() == "", "сделка проходит проверку")
	_check(session.accept(), "сделка применяется")
	_check(state.inventory_count("grain") == 3, "отданное списано")
	_check(state.inventory_count("salt") == 1, "полученное зачислено")
	_check(int(session.stock.get("salt", 0)) == 3, "сток уменьшен")
	_check(state.money == 1000 - expected, "деньги списаны по балансу")
	_check(session.is_empty(), "сделка очищена после применения")
	_check(not session.accept(), "пустую сделку повторно не принять")

	var restored := GameState.new()
	restored.apply_dict(state.to_dict())
	_check(restored.merchant_stock.size() == state.merchant_stock.size(), "сток переживает сериализацию")

	var fresh := GameState.new()
	TradeSystem.ensure_stock(fresh, city)
	_check(fresh.merchant_stock.has(city.id), "сток создаётся на приходе")
	var stock: Dictionary = fresh.merchant_stock[city.id]
	_check(stock.size() >= 3 and stock.size() <= 6, "в стоке 3-6 позиций")
	stock["salt"] = 8
	TradeSystem.ensure_stock(fresh, city)
	_check(int(fresh.merchant_stock[city.id].get("salt", 0)) == 8, "пополнение не превышает кап")

	var twice := GameState.new()
	TradeSystem.ensure_stock(twice, city)
	var before: Dictionary = (twice.merchant_stock[city.id] as Dictionary).duplicate()
	TradeSystem.ensure_stock(twice, city)
	var grew := false
	for gid in before.keys():
		if int(twice.merchant_stock[city.id].get(gid, 0)) > int(before.get(gid, 0)):
			grew = true
	_check(grew, "повторный приход пополняет сток")

func _suite_schema() -> void:
	var bundle := _bundle()
	bundle["schemas"] = {}
	for path in DataLoader.schemas.keys():
		bundle["schemas"][path] = REQUIRED_SCHEMA
	_check(DataValidator.validate_all(bundle).is_empty(), "данные соответствуют схеме V2")

	var stale := _bundle()
	stale["schemas"] = {"res://data/goods.json": 1}
	_check(not DataValidator.validate_all(stale).is_empty(), "устаревшая schema_version ловится")

	var bad_type := _bundle()
	var broken = GoodDef.new()
	broken.id = "broken"
	broken.name = ""
	broken.base_price = 0
	bad_type["goods"]["broken"] = broken
	_check(not DataValidator.validate_all(bad_type).is_empty(), "пустые поля ловятся")
	DataLoader.goods.erase("broken")

	var bad_mod := _bundle()
	var mod_poi = PoiDef.new()
	mod_poi.id = "mod_poi"
	mod_poi.subtype = "ruins"
	mod_poi.title = "T"
	mod_poi.text = "t"
	mod_poi.lore_fragment_id = "lore_bandits_1"
	var mod_choice = ChoiceDef.new()
	mod_choice.id = "c"
	mod_choice.label = "L"
	mod_choice.condition = "true"
	mod_choice.effects.append({"type": "price_mod", "goodId": "grain", "value": 0.5, "duration": 2})
	mod_poi.choices.append(mod_choice)
	bad_mod["pois"]["mod_poi"] = mod_poi
	_check(not DataValidator.validate_all(bad_mod).is_empty(), "price_mod без cityId ловится")
	DataLoader.pois.erase("mod_poi")

	var bad_step := _bundle()
	var step_poi = PoiDef.new()
	step_poi.id = "step_poi"
	step_poi.subtype = "ruins"
	step_poi.title = "T"
	step_poi.text = "t"
	step_poi.lore_fragment_id = "lore_bandits_1"
	step_poi.steps = [{"step_id": "a", "next_step_id": "nope"}]
	bad_step["pois"]["step_poi"] = step_poi
	_check(not DataValidator.validate_all(bad_step).is_empty(), "битая цепочка шагов ловится")
	DataLoader.pois.erase("step_poi")

func _suite_save_v2() -> void:
	var graph = MapGenerator.generate(11, DataLoader.map_weights)
	if graph == null:
		_check(false, "граф для сейв-тестов")
		return

	var first := GameState.new()
	first.money = 1
	first.seed = 11
	var second := GameState.new()
	second.money = 2
	second.seed = 11

	SaveSystem.clear()
	_check(SaveSystem.save(first, graph), "первая запись")
	_check(SaveSystem.save(second, graph), "вторая запись")
	_check(FileAccess.file_exists("user://save.json.bak"), "создана резервная копия")
	_check(not FileAccess.file_exists("user://save.json.tmp"), "временный файл убран")

	var actual := SaveSystem.load_save()
	_check(not actual.is_empty(), "актуальный сейв читается")
	if not actual.is_empty():
		_check(int(actual["state"].money) == 2, "читается последнее состояние")

	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	file.store_string("{ битый")
	file.close()
	var recovered := SaveSystem.load_save()
	_check(not recovered.is_empty(), "битый сейв восстанавливается из копии")
	if not recovered.is_empty():
		_check(int(recovered["state"].money) == 1, "восстановлено предыдущее состояние")

	var v1 := {
		"version": 1,
		"state": {"money": 77, "seed": 11, "inventory": [{"goodId": "grain", "qty": 2}]},
		"map": graph.to_dict(),
	}
	var v1_file := FileAccess.open("user://save.json", FileAccess.WRITE)
	v1_file.store_string(JSON.stringify(v1))
	v1_file.close()
	var migrated := SaveSystem.load_save()
	_check(not migrated.is_empty(), "сейв V1 мигрирует")
	if not migrated.is_empty():
		_check(int(migrated["state"].money) == 77, "состояние V1 сохранено")
		_check(migrated["state"].merchant_stock is Dictionary, "поле V2 добавлено")
		_check(migrated["state"].rng_counter == 0, "счётчик RNG инициализирован")

	SaveSystem.clear()

func _suite_guard() -> void:
	var search := {
		"type": "guard_search", "baseFine": 25,
		"fineStatusId": "smuggler_mark", "fineDuration": 3,
		"cleanStatusId": "patrol", "cleanDuration": 1,
		"fineText": "Штраф {fine}", "cleanText": "Чисто",
	}

	var clean := GameState.new()
	clean.money = 100
	clean.inventory_add("grain", 1)
	var clean_result := EffectExecutor.execute([search], clean)
	_check(clean.money == 100, "пустой груз: штрафа нет")
	_check(StatusSystem.has(clean, "patrol"), "пустой груз: patrol")
	_check(not StatusSystem.has(clean, "smuggler_mark"), "пустой груз: без отметки")
	_check(clean_result["result_texts"].has("Чисто"), "пустой груз: текст досмотра")

	var dirty := GameState.new()
	dirty.money = 100
	dirty.inventory_add("contraband", 1)
	var dirty_result := EffectExecutor.execute([search], dirty)
	_check(dirty.money == 75, "контрабанда: базовый штраф 25")
	_check(StatusSystem.has(dirty, "smuggler_mark"), "контрабанда: отметка выдана")
	_check(str(dirty_result["result_texts"][0]).contains("25"), "контрабанда: сумма в тексте")

	var guarded := GameState.new()
	guarded.money = 100
	guarded.inventory_add("contraband", 1)
	StatusSystem.add(guarded, "patrol", 2)
	EffectExecutor.execute([search], guarded)
	_check(guarded.money == 100 - maxi(1, roundi(25.0 * 0.5)), "patrol делит штраф вдвое")

	var marked := GameState.new()
	marked.money = 100
	marked.inventory_add("contraband", 1)
	StatusSystem.add(marked, "smuggler_mark", 2)
	EffectExecutor.execute([search], marked)
	_check(marked.money == 100 - maxi(1, roundi(25.0 * 1.5)), "smuggler_mark умножает штраф")

	var both := GameState.new()
	both.money = 100
	both.inventory_add("contraband", 1)
	StatusSystem.add(both, "patrol", 2)
	StatusSystem.add(both, "smuggler_mark", 2)
	EffectExecutor.execute([search], both)
	_check(both.money == 100 - maxi(1, roundi(25.0 * 0.75)), "статусы перемножаются")

	var broke := GameState.new()
	broke.money = 5
	broke.inventory_add("contraband", 1)
	EffectExecutor.execute([search], broke)
	_check(broke.money == -20, "штраф уводит в минус")

func _suite_price_mod() -> void:
	var state := GameState.new()
	state.price_history["turnover:x"] = 12
	EconomySystem.add_price_mod(state, "city_ironford", "grain", 0.5, 2)
	_check(is_equal_approx(state.price_mod("city_ironford", "grain"), 0.5), "мод применён")
	state.tick_price_mods()
	_check(is_equal_approx(state.price_mod("city_ironford", "grain"), 0.5), "мод жив после первого тика")
	state.tick_price_mods()
	_check(is_equal_approx(state.price_mod("city_ironford", "grain"), 1.0), "мод снят после второго тика")
	_check(not state.price_history.has("mod:0"), "запись мода удалена")
	_check(int(state.price_history.get("turnover:x", 0)) == 12, "счётчик оборота не тронут")

func _suite_effect_limits() -> void:
	var tight := GameState.new()
	tight.inventory_capacity = 1
	tight.inventory_add("grain", 1)
	var tight_result := EffectExecutor.execute([{"type": "inventory_add", "goodId": "salt", "qty": 1}], tight)
	_check(tight.inventory_count("salt") == 0, "нет слота: товар не выдан")
	_check(tight_result["refusals"].has("MSG_NO_SLOTS"), "нет слота: отказ виден")

	var max_w := int(DataLoader.map_weights.get("balance", {}).get("max_weight", 30))
	var heavy := GameState.new()
	heavy.inventory_capacity = 99
	heavy.inventory_add("iron", int(ceil(float(max_w) / 3.0)))
	var heavy_result := EffectExecutor.execute([{"type": "inventory_add", "goodId": "iron", "qty": 1}], heavy)
	_check(heavy_result["refusals"].has("MSG_TRADE_WEIGHT"), "перевес: отказ виден")

	var free := GameState.new()
	var free_result := EffectExecutor.execute([{"type": "inventory_add", "goodId": "grain", "qty": 2}], free)
	_check(free.inventory_count("grain") == 2, "места хватает: товар выдан")
	_check(free_result["refusals"].is_empty(), "места хватает: отказа нет")
