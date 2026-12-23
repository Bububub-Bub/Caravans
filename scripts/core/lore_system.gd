extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const LoreDef := preload("res://scripts/data/lore_def.gd")

func unlock(state: GameState, lore_id: String) -> bool:
	if state == null or not DataLoader.lore.has(lore_id):
		return false
	if state.lore_discovered.has(lore_id):
		return false
	state.lore_discovered.append(lore_id)
	EventBus.lore_unlocked.emit(lore_id)
	return true

func is_unlocked(state: GameState, lore_id: String) -> bool:
	return state != null and state.lore_discovered.has(lore_id)

func get_by_category(state: GameState, category: String) -> Array:
	var out: Array = []
	if state == null:
		return out
	for lid in state.lore_discovered:
		var def: LoreDef = DataLoader.lore.get(lid)
		if def != null and def.category == category:
			out.append(def)
	return out