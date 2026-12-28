extends Node

const GameStateScript := preload("res://scripts/core/game_state.gd")
const MapGraphScript := preload("res://scripts/core/map_graph.gd")

const SAVE_PATH := "user://save.json"
const TMP_PATH := "user://save.json.tmp"
const BAK_PATH := "user://save.json.bak"
const SAVE_VERSION := 2

var last_error: String = ""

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

	if _decode(_read_parsed(TMP_PATH)).is_empty():
		push_error("SaveSystem.save: временный файл не прошёл проверку")
		_remove(TMP_PATH)
		return false

	var dir := DirAccess.open("user://")
	if dir == null:
		return false

	var moved_backup := false
	if FileAccess.file_exists(SAVE_PATH):
		var current := _read_parsed(SAVE_PATH)
		if not _decode(current).is_empty():
			_remove(BAK_PATH)
			if dir.rename("save.json", "save.json.bak") != OK:
				_remove(TMP_PATH)
				return false
			moved_backup = true
		else:
			if dir.remove("save.json") != OK:
				_remove(TMP_PATH)
				return false

	if dir.rename("save.json.tmp", "save.json") != OK:
		if moved_backup:
			dir.rename("save.json.bak", "save.json")
		_remove(TMP_PATH)
		return false
	return true

func load_save() -> Dictionary:
	last_error = ""
	for path in [SAVE_PATH, BAK_PATH, TMP_PATH]:
		var raw := _read_parsed(path)
		if raw.is_empty():
			continue
		var version: Variant = raw.get("save_version", raw.get("version", 1))
		if _integer(version) and int(version) > SAVE_VERSION:
			last_error = "unsupported"
			push_error("SaveSystem.load_save: сохранение создано более новой версией игры")
			return {}
		var decoded := _decode(raw)
		if not decoded.is_empty():
			if path != SAVE_PATH:
				push_warning("SaveSystem.load_save: использовано резервное сохранение")
			return decoded
	last_error = "corrupt"
	return {}

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BAK_PATH) or FileAccess.file_exists(TMP_PATH)

func clear() -> void:
	for path in [SAVE_PATH, TMP_PATH, BAK_PATH]:
		_remove(path)

func _decode(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var version: Variant = raw.get("save_version", raw.get("version", 1))
	if not _integer(version) or int(version) < 1 or int(version) > SAVE_VERSION:
		return {}
	if typeof(raw.get("state")) != TYPE_DICTIONARY or typeof(raw.get("map")) != TYPE_DICTIONARY:
		return {}
	var payload := raw.duplicate(true)
	if int(version) == 1:
		payload = _migrate_v1_to_v2(payload)
	var s: Dictionary = payload["state"]
	var m: Dictionary = payload["map"]
	if not _valid_map(m) or not _valid_state(s, m):
		return {}
	var state = GameStateScript.new()
	state.apply_dict(s)
	var graph = MapGraphScript.new()
	graph.apply_dict(m)
	return {"state": state, "graph": graph}

func _integer(v: Variant) -> bool:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return false
	return is_finite(float(v)) and float(v) == floor(float(v))

func _valid_map(m: Dictionary) -> bool:
	if m.has("seed") and not _integer(m["seed"]):
		return false
	if typeof(m.get("nodes")) != TYPE_ARRAY:
		return false
	var nodes: Array = m["nodes"]
	if nodes.is_empty() or nodes.size() > 1000:
		return false
	var by_id: Dictionary = {}
	var layers: Dictionary = {}
	for n in nodes:
		if typeof(n) != TYPE_DICTIONARY:
			return false
		for key in ["id", "type", "ref"]:
			if typeof(n.get(key)) != TYPE_STRING:
				return false
		if n["id"] == "" or by_id.has(n["id"]):
			return false
		if not _integer(n.get("layer")) or not _integer(n.get("index")):
			return false
		var layer := int(n["layer"])
		if layer < 0 or layer >= 100 or int(n["index"]) < 0:
			return false
		if n.has("subtype") and typeof(n["subtype"]) != TYPE_STRING:
			return false
		if n.has("visited") and typeof(n["visited"]) != TYPE_BOOL:
			return false
		if n["type"] == "city":
			if not DataLoader.cities.has(n["ref"]):
				return false
		elif n["type"] == "poi":
			if not DataLoader.pois.has(n["ref"]):
				return false
		else:
			return false
		if typeof(n.get("next")) != TYPE_ARRAY:
			return false
		by_id[n["id"]] = n
		layers[layer] = true
	for i in layers.size():
		if not layers.has(i):
			return false
	for n in nodes:
		var seen: Dictionary = {}
		for target in n["next"]:
			if typeof(target) != TYPE_STRING or not by_id.has(target) or seen.has(target):
				return false
			seen[target] = true
			if int(by_id[target]["layer"]) != int(n["layer"]) + 1:
				return false
	return true

func _valid_state(s: Dictionary, m: Dictionary) -> bool:
	for key in ["seed", "act", "money", "startMoney", "inventoryCapacity", "rngCounter"]:
		if s.has(key) and not _integer(s[key]):
			return false
	if int(s.get("rngCounter", 0)) < 0 or int(s.get("inventoryCapacity", 12)) < 0:
		return false
	for key in ["inventory", "statuses", "loreDiscovered", "visitedNodes", "rumorsBought", "poiTexts", "poiRefusals"]:
		if s.has(key) and typeof(s[key]) != TYPE_ARRAY:
			return false
	for key in ["reputation", "priceHistory", "merchantStock", "tradeDraft"]:
		if s.has(key) and typeof(s[key]) != TYPE_DICTIONARY:
			return false
	for key in ["tutorialSeenCity", "tutorialSeenPoi", "nodeActive", "poiDone", "rested"]:
		if s.has(key) and typeof(s[key]) != TYPE_BOOL:
			return false

	var current: Variant = s.get("currentNodeId", "")
	if typeof(current) != TYPE_STRING:
		return false
	var node_ids: Dictionary = {}
	for n in m["nodes"]:
		node_ids[n["id"]] = true
	if current != "" and not node_ids.has(current):
		return false

	var goods_seen: Dictionary = {}
	for slot in s.get("inventory", []):
		if typeof(slot) != TYPE_DICTIONARY or typeof(slot.get("goodId")) != TYPE_STRING:
			return false
		if not DataLoader.goods.has(slot["goodId"]) or goods_seen.has(slot["goodId"]):
			return false
		if not _integer(slot.get("qty")) or int(slot["qty"]) <= 0:
			return false
		goods_seen[slot["goodId"]] = true

	for st in s.get("statuses", []):
		if typeof(st) != TYPE_DICTIONARY or typeof(st.get("statusId")) != TYPE_STRING:
			return false
		if not DataLoader.statuses.has(st["statusId"]):
			return false
		if not _integer(st.get("remaining")) or int(st["remaining"]) <= 0:
			return false

	for key in ["loreDiscovered", "visitedNodes", "rumorsBought", "poiTexts", "poiRefusals"]:
		for value in s.get(key, []):
			if typeof(value) != TYPE_STRING:
				return false

	for value in s.get("reputation", {}).values():
		if not _integer(value):
			return false

	for city_id in s.get("merchantStock", {}):
		var stock: Variant = s["merchantStock"][city_id]
		if not DataLoader.cities.has(city_id) or not _valid_goods_counts(stock, true):
			return false

	var draft: Dictionary = s.get("tradeDraft", {})
	if not draft.is_empty():
		if typeof(draft.get("cityId")) != TYPE_STRING or not DataLoader.cities.has(draft["cityId"]):
			return false
		for key in ["give", "take"]:
			if not _valid_goods_counts(draft.get(key), false):
				return false

	var history: Dictionary = s.get("priceHistory", {})
	for key in history:
		var entry: Variant = history[key]
		if _integer(entry):
			continue
		if typeof(entry) != TYPE_ARRAY:
			return false
		for mod in entry:
			if typeof(mod) != TYPE_DICTIONARY:
				return false
			if typeof(mod.get("cityId")) != TYPE_STRING or typeof(mod.get("goodId")) != TYPE_STRING:
				return false
			if not _integer(mod.get("remaining")):
				return false
			var value: Variant = mod.get("value")
			if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
				return false
			if not is_finite(float(value)) or float(value) <= 0.0:
				return false
			if mod.has("op") and mod["op"] != "mul":
				return false
	return true

func _valid_goods_counts(value: Variant, allow_zero: bool) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	for gid in value:
		if not DataLoader.goods.has(gid) or not _integer(value[gid]):
			return false
		var minimum := 0 if allow_zero else 1
		if int(value[gid]) < minimum:
			return false
	return true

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

func _migrate_v1_to_v2(payload: Dictionary) -> Dictionary:
	var data := payload.duplicate(true)
	data.erase("version")
	data["save_version"] = 2
	var state: Dictionary = data["state"]
	var defaults := {
		"merchantStock": {},
		"tutorialSeenCity": false,
		"tutorialSeenPoi": false,
		"rumorsBought": [],
		"priceHistory": {},
		"rngCounter": 0,
	}
	for key in defaults:
		if not state.has(key):
			state[key] = defaults[key]
	data["state"] = state
	return data
