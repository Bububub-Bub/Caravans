extends Node

const GameStateScript := preload("res://scripts/core/game_state.gd")
const MapGraphScript := preload("res://scripts/core/map_graph.gd")

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

func save(state, graph) -> bool:
	if state == null or graph == null:
		push_error("SaveSystem.save: пустое состояние или граф")
		return false
	var payload := {"version": SAVE_VERSION, "state": state.to_dict(), "map": graph.to_dict()}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem.save: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true

func load_save() -> Dictionary:
	if not has_save():
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem.load_save: сейв не парсится")
		return {}
	var d: Dictionary = parsed
	if int(d.get("version", -1)) != SAVE_VERSION:
		push_warning("SaveSystem.load_save: несовпадение версии сейва")
		return {}
	var state = GameStateScript.new()
	state.apply_dict(d.get("state", {}))
	var graph = MapGraphScript.new()
	graph.apply_dict(d.get("map", {}))
	if graph.nodes_by_id.is_empty():
		push_error("SaveSystem.load_save: пустой граф в сейве")
		return {}
	return {"state": state, "graph": graph}

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func clear() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))