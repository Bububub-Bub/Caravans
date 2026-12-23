extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const StatusDef := preload("res://scripts/data/status_def.gd")

func add(state: GameState, status_id: String, duration: int = -1) -> void:
	if state == null or not DataLoader.statuses.has(status_id):
		return
	var def: StatusDef = DataLoader.statuses[status_id]
	var turns := duration if duration > 0 else def.duration
	for entry in state.statuses:
		if str(entry.get("statusId", "")) == status_id:
			entry["remaining"] = maxi(int(entry.get("remaining", 0)), turns)
			EventBus.status_added.emit(status_id)
			return
	state.statuses.append({"statusId": status_id, "remaining": turns})
	EventBus.status_added.emit(status_id)

func remove(state: GameState, status_id: String) -> void:
	if state == null:
		return
	for i in range(state.statuses.size() - 1, -1, -1):
		if str(state.statuses[i].get("statusId", "")) == status_id:
			state.statuses.remove_at(i)
			EventBus.status_expired.emit(status_id)
			return

func has(state: GameState, status_id: String) -> bool:
	if state == null:
		return false
	for entry in state.statuses:
		if str(entry.get("statusId", "")) == status_id:
			return true
	return false

func tick(state: GameState) -> Array[String]:
	var expired: Array[String] = []
	if state == null:
		return expired
	for i in range(state.statuses.size() - 1, -1, -1):
		var entry: Dictionary = state.statuses[i]
		entry["remaining"] = int(entry.get("remaining", 0)) - 1
		if int(entry["remaining"]) <= 0:
			expired.append(str(entry.get("statusId", "")))
			state.statuses.remove_at(i)
	for sid in expired:
		EventBus.status_expired.emit(sid)
	return expired

func modifier(state: GameState, target: String) -> float:
	var result := 1.0
	if state == null:
		return result
	for entry in state.statuses:
		var def: StatusDef = DataLoader.statuses.get(str(entry.get("statusId", "")))
		if def == null:
			continue
		for mod in def.modifiers:
			if str(mod.get("target", "")) != target:
				continue
			if str(mod.get("op", "mul")) == "mul":
				result *= float(mod.get("value", 1.0))
	return result

func blocks_good(state: GameState, good_id: String) -> bool:
	if state == null:
		return false
	for entry in state.statuses:
		var def: StatusDef = DataLoader.statuses.get(str(entry.get("statusId", "")))
		if def == null:
			continue
		for mod in def.modifiers:
			if str(mod.get("target", "")) == "block_good:%s" % good_id:
				return true
	return false

func debuffs(state: GameState) -> Array[String]:
	var out: Array[String] = []
	if state == null:
		return out
	for entry in state.statuses:
		var def: StatusDef = DataLoader.statuses.get(str(entry.get("statusId", "")))
		if def != null and def.kind == "debuff":
			out.append(def.id)
	return out