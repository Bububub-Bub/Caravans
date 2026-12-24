extends Node

const GameStateScript := preload("res://scripts/core/game_state.gd")
const MapGraphScript := preload("res://scripts/core/map_graph.gd")

const SAVE_PATH := "user://save.json"
const TMP_PATH := "user://save.json.tmp"
const BAK_PATH := "user://save.json.bak"
const SAVE_VERSION := 2

const MIGRATIONS := {1: "_migrate_v1_to_v2"}

func save(state, graph) -> bool:
	if state == null or graph == null:
		push_error("SaveSystem.save: пустое состояние или граф")
		return false
	var payload := {
		"save_version": SAVE_VERSION,
		"created_at": Time.get_datetime_string_from_system(),
		"state": state.to_dict(),
		"map": graph.to_dict(),
	}
	var file := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem.save: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()

	if typeof(JSON.parse_string(FileAccess.get_file_as_string(TMP_PATH))) != TYPE_DICTIONARY:
		push_error("SaveSystem.save: временный файл не читается")
		_remove(TMP_PATH)
		return false

	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BAK_PATH):
			_remove(BAK_PATH)
		dir.rename("save.json", "save.json.bak")
	dir.rename("save.json.tmp", "save.json")
	return true

func load_save() -> Dictionary:
	var raw := _read_parsed(SAVE_PATH)
	if raw.is_empty():
		raw = _read_parsed(BAK_PATH)
		if raw.is_empty():
			return {}
		push_warning("SaveSystem.load_save: основной сейв битый, взят резервный")

	var payload := _migrate(raw)
	if int(payload.get("save_version", 0)) != SAVE_VERSION:
		push_error("SaveSystem.load_save: версия сейва не поддержана")
		return {}

	var state = GameStateScript.new()
	state.apply_dict(payload.get("state", {}))
	var graph = MapGraphScript.new()
	graph.apply_dict(payload.get("map", {}))
	if graph.nodes_by_id.is_empty():
		push_error("SaveSystem.load_save: пустой граф в сейве")
		return {}
	return {"state": state, "graph": graph}

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BAK_PATH)

func clear() -> void:
	for path in [SAVE_PATH, TMP_PATH, BAK_PATH]:
		_remove(path)

func _read_parsed(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}

func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _migrate(payload: Dictionary) -> Dictionary:
	var version := int(payload.get("save_version", payload.get("version", 1)))
	var data := payload.duplicate(true)
	while version < SAVE_VERSION:
		var method: String = MIGRATIONS.get(version, "")
		if method == "":
			break
		data = call(method, data)
		version += 1
	return data

## V1 → V2: добавление полей V2 и переименование версии.
func _migrate_v1_to_v2(payload: Dictionary) -> Dictionary:
	var data := payload.duplicate(true)
	data.erase("version")
	data["save_version"] = 2
	var state: Dictionary = data.get("state", {})
	if not state.has("merchantStock"):
		state["merchantStock"] = {}
	if not state.has("tutorialSeenCity"):
		state["tutorialSeenCity"] = false
	if not state.has("tutorialSeenPoi"):
		state["tutorialSeenPoi"] = false
	if not state.has("rumorsBought"):
		state["rumorsBought"] = []
	if not state.has("priceHistory"):
		state["priceHistory"] = {}
	if not state.has("rngCounter"):
		state["rngCounter"] = 0
	data["state"] = state
	return data
