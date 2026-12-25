extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const MapGraph := preload("res://scripts/core/map_graph.gd")

var state: GameState = null
var graph: MapGraph = null

func new_game(seed_value: int) -> void:
	state = GameState.new()
	state.seed = seed_value
	var bal: Dictionary = DataLoader.map_weights.get("balance", {})
	state.money = int(bal.get("start_money", 100))
	state.start_money = state.money
	state.inventory_capacity = int(bal.get("inventory_capacity", 12))
	graph = MapGenerator.generate(seed_value, DataLoader.map_weights)
	if graph == null:
		push_error("Game.new_game: карта не сгенерирована")

func continue_game() -> bool:
	var loaded := SaveSystem.load_save()
	if loaded.is_empty():
		return false
	state = loaded["state"]
	graph = loaded["graph"]
	return true

func move_to(node_id: String) -> void:
	if state == null or graph == null:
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
	EventBus.node_selected.emit(node_id)

	var result := NodeResolver.resolve(node, state)
	StatusSystem.tick(state)
	state.tick_price_mods()
	SaveSystem.save(state, graph)

	if state.money < 0 and not _has_any_goods():
		EventBus.game_over.emit("bankruptcy")
		return
	EventBus.node_resolved.emit(node_id, result)

func leave_node() -> void:
	if state == null or graph == null:
		return
	var final = graph.get_final_node()
	if final != null and final.id == state.current_node_id:
		EventBus.act_finished.emit(_summary())

func _has_any_goods() -> bool:
	for slot in state.inventory:
		if int(slot.get("qty", 0)) > 0:
			return true
	return false

func _summary() -> Dictionary:
	return {
		"start_money": state.start_money,
		"end_money": state.money,
		"profit": state.money - state.start_money,
		"lore": state.lore_discovered.size(),
		"lore_total": DataLoader.lore.size(),
		"visited": state.visited_nodes.size(),
		"target": int(DataLoader.map_weights.get("balance", {}).get("target_money", 300)),
	}
