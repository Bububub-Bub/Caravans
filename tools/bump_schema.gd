extends Node

const FILES := [
	"res://data/goods.json", "res://data/cities.json", "res://data/poi.json",
	"res://data/statuses.json", "res://data/lore.json",
]
const MAP_FILE := "res://data/map_weights.json"

func _ready() -> void:
	for path in FILES:
		_wrap_items(path)
	_wrap_data(MAP_FILE)
	print("schema_version=2 проставлен")
	get_tree().quit()

func _wrap_items(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var items: Array = []
	if typeof(parsed) == TYPE_ARRAY:
		items = parsed
	elif typeof(parsed) == TYPE_DICTIONARY:
		var got: Variant = (parsed as Dictionary).get("items", [])
		items = got if typeof(got) == TYPE_ARRAY else []
	else:
		push_error("не читается: %s" % path)
		return
	_write(path, {"schema_version": 2, "items": items})

func _wrap_data(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload: Dictionary = {}
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		var existing: Variant = d.get("data", null)
		if typeof(existing) == TYPE_DICTIONARY and not (existing as Dictionary).is_empty():
			payload = existing
		else:
			for key in d.keys():
				if key != "schema_version" and key != "data":
					payload[key] = d[key]
	_write(path, {"schema_version": 2, "data": payload})

func _write(path: String, wrapper: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(wrapper, "\t"))
	file.close()
