extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const MapGraph := preload("res://scripts/core/map_graph.gd")

var state: GameState = null
var graph: MapGraph = null

func new_game(seed_value: int) -> bool:
	var next_graph: MapGraph = MapGenerator.generate(seed_value, DataLoader.map_weights)
	if next_graph == null:
		push_error("Game.new_game: карта не сгенерирована")
		return false
	var next_state := GameState.new()
	next_state.seed = seed_value
	var bal: Dictionary = DataLoader.map_weights.get("balance", {})
	next_state.money = int(bal.get("start_money", 100))
	next_state.start_money = next_state.money
	next_state.inventory_capacity = int(bal.get("inventory_capacity", 12))
	SaveSystem.clear()
	state = next_state
	graph = next_graph
	autosave()
	return true

func continue_game() -> bool:
	var loaded := SaveSystem.load_save()
	if loaded.is_empty():
		return false
	state = loaded["state"]
	graph = loaded["graph"]
	return true

func resume_loaded() -> void:
	if state == null or graph == null or state.ended:
		return
	if is_bankrupt():
		_fail()

func autosave() -> bool:
	if state == null or graph == null or state.ended:
		return false
	return SaveSystem.save(state, graph)

func move_to(node_id: String) -> void:
	if state == null or graph == null or state.ended or state.node_active:
		return
	var ids: Array[String] = []
	for n in graph.get_available_nodes(state.current_node_id):
		ids.append(n.id)
	if not ids.has(node_id):
		return
	var node = graph.get_node_by_id(node_id)
	if node == null:
		return
	graph.mark_visited(node_id)
	state.current_node_id = node_id
	if not state.visited_nodes.has(node_id):
		state.visited_nodes.append(node_id)
	state.node_active = true
	state.poi_done = false
	state.poi_texts = []
	state.poi_refusals = []
	state.rested = false
	state.trade_draft = {}
	EventBus.node_selected.emit(node_id)

	var result := NodeResolver.resolve(node, state)
	StatusSystem.tick(state)
	state.tick_price_mods()

	if is_bankrupt():
		_fail()
		return
	autosave()
	EventBus.node_resolved.emit(node_id, result)

func is_bankrupt() -> bool:
	return state != null and state.money < 0 and not _has_any_goods()

func choose_poi(choice) -> bool:
	if state == null or graph == null or state.ended or not state.node_active or state.poi_done:
		return false
	var node = graph.get_node_by_id(state.current_node_id)
	if node == null or node.node_type != "poi":
		return false
	var poi = DataLoader.pois.get(node.ref_id)
	if poi == null or not poi.choices.has(choice):
		return false
	if not ConditionParser.evaluate(choice.condition, state):
		return false
	var result := EffectExecutor.execute(choice.effects, state)
	var texts: Array = []
	if choice.result_text != "" or choice.result_text_key != "":
		texts.append(DataLoader.loc(choice.result_text_key, choice.result_text))
	texts.append_array(result["result_texts"])
	state.poi_done = true
	state.poi_texts = texts
	state.poi_refusals = (result["refusals"] as Array).duplicate()
	autosave()
	return true

func leave_node() -> void:
	if state == null or graph == null or state.ended or not state.node_active:
		return
	if is_bankrupt():
		_fail()
		return
	state.node_active = false
	state.trade_draft = {}
	var final = graph.get_final_node()
	if final != null and final.id == state.current_node_id:
		var summary := _summary()
		state.ended = true
		SaveSystem.clear()
		EventBus.act_finished.emit(summary)
		return
	autosave()

func _fail() -> void:
	state.ended = true
	SaveSystem.clear()
	EventBus.game_over.emit("bankruptcy")

func buy_rumor(city_id: String, index: int) -> String:
	if not _in_city(city_id):
		return "MSG_NO_GOOD"
	var city = DataLoader.cities[city_id]
	if index < 0 or index >= city.rumors.size():
		return "MSG_NO_GOOD"
	var key := "%s:%d" % [city_id, index]
	if state.rumors_bought.has(key):
		return ""
	var cost := int(DataLoader.map_weights.get("balance", {}).get("rumor_cost", 5))
	if state.money < cost:
		return "MSG_NO_MONEY"
	state.rumors_bought.append(key)
	state.set_money(state.money - cost)
	autosave()
	return ""

func can_rest(city_id: String) -> bool:
	if not _in_city(city_id) or state.rested:
		return false
	var cost := int(DataLoader.map_weights.get("balance", {}).get("rest_cost", 15))
	return not StatusSystem.debuffs(state).is_empty() and state.money >= cost

func rest(city_id: String) -> bool:
	if not can_rest(city_id):
		return false
	var cost := int(DataLoader.map_weights.get("balance", {}).get("rest_cost", 15))
	var debuffs: Array[String] = StatusSystem.debuffs(state)
	state.rested = true
	StatusSystem.remove(state, debuffs[0])
	state.set_money(state.money - cost)
	autosave()
	return true

func mark_tutorial(kind: String) -> bool:
	if state == null or state.ended:
		return false
	if kind == "city":
		if state.tutorial_seen_city:
			return false
		state.tutorial_seen_city = true
	elif kind == "poi":
		if state.tutorial_seen_poi:
			return false
		state.tutorial_seen_poi = true
	else:
		return false
	autosave()
	return true

func _in_city(city_id: String) -> bool:
	if state == null or graph == null or state.ended or not state.node_active:
		return false
	var node = graph.get_node_by_id(state.current_node_id)
	return node != null and node.node_type == "city" and node.ref_id == city_id and DataLoader.cities.has(city_id)

func _has_any_goods() -> bool:
	for slot in state.inventory:
		if int(slot.get("qty", 0)) > 0:
			return true
	return false

func _summary() -> Dictionary:
	return {
		"seed": state.seed,
		"start_money": state.start_money,
		"end_money": state.money,
		"profit": state.money - state.start_money,
		"lore": state.lore_discovered.size(),
		"lore_total": DataLoader.lore.size(),
		"visited": state.visited_nodes.size(),
		"target": int(DataLoader.map_weights.get("balance", {}).get("target_money", 300)),
	}
