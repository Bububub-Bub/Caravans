extends Node

const GoodDef := preload("res://scripts/data/good_def.gd")
const CityDef := preload("res://scripts/data/city_def.gd")
const PoiDef := preload("res://scripts/data/poi_def.gd")
const StatusDef := preload("res://scripts/data/status_def.gd")
const LoreDef := preload("res://scripts/data/lore_def.gd")

const SCHEMA_VERSION := 2

var goods: Dictionary = {}
var cities: Dictionary = {}
var pois: Dictionary = {}
var statuses: Dictionary = {}
var lore: Dictionary = {}
var map_weights: Dictionary = {}
var schemas: Dictionary = {}
var loc_table: Dictionary = {}
var raw_data: Dictionary = {}
var loaded: bool = false
var _locale_applied: bool = false

func _ready() -> void:
	load_all()

func load_all() -> void:
	if loaded:
		return
	goods.clear()
	cities.clear()
	pois.clear()
	statuses.clear()
	lore.clear()
	map_weights.clear()
	schemas.clear()
	loc_table.clear()
	raw_data.clear()

	for d in _read_collection("res://data/goods.json").get("items", []):
		var g = GoodDef.new()
		g.apply_dict(d)
		goods[g.id] = g
	for d in _read_collection("res://data/cities.json").get("items", []):
		var c = CityDef.new()
		c.apply_dict(d)
		cities[c.id] = c
	for d in _read_collection("res://data/poi.json").get("items", []):
		var p = PoiDef.new()
		p.apply_dict(d)
		pois[p.id] = p
	for d in _read_collection("res://data/statuses.json").get("items", []):
		var s = StatusDef.new()
		s.apply_dict(d)
		statuses[s.id] = s
	for d in _read_collection("res://data/lore.json").get("items", []):
		var l = LoreDef.new()
		l.apply_dict(d)
		lore[l.id] = l

	var weights := _read_collection("res://data/map_weights.json")
	map_weights = (weights.get("data", {}) as Dictionary).duplicate(true)
	loc_table = _read_loc()
	_apply_locale()
	loaded = true

	var errors := DataValidator.validate_all({
		"goods": goods, "cities": cities, "pois": pois,
		"statuses": statuses, "lore": lore, "schemas": schemas,
		"map_weights": map_weights, "loc": loc_table,
	})
	for e in errors:
		push_error("DataValidator: %s" % e)

func _read_collection(path: String) -> Dictionary:
	var parsed: Variant = _read_json(path)
	if typeof(parsed) == TYPE_ARRAY:
		schemas[path] = 0
		return {"schema": 0, "items": parsed, "data": {}}
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		schemas[path] = int(d.get("schema_version", 0))
		var items: Variant = d.get("items", [])
		var payload: Variant = d.get("data", {})
		var result_items: Array = items if typeof(items) == TYPE_ARRAY else []
		if path != "res://data/map_weights.json":
			raw_data[path.get_file().get_basename()] = result_items.duplicate(true)
		return {
			"schema": int(d.get("schema_version", 0)),
			"items": result_items,
			"data": payload if typeof(payload) == TYPE_DICTIONARY else {},
		}
	push_error("DataLoader: неожиданная структура %s" % path)
	schemas[path] = 0
	return {"schema": 0, "items": [], "data": {}}

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: нет файла %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("DataLoader: битый JSON %s" % path)
	return parsed

func _read_loc() -> Dictionary:
	var parsed: Variant = _read_json("res://data/loc_ru.json")
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: loc_ru.json должен быть JSON-объектом")
		return {}
	return parsed

func loc(key: String, fallback: String = "") -> String:
	if key == "":
		return fallback
	var raw := str(loc_table.get(key, ""))
	if raw != "":
		return tr(raw)
	return fallback if fallback != "" else key

func faction_name(faction_id: String) -> String:
	var names: Dictionary = map_weights.get("factions", {})
	return loc("FACTION_%s" % faction_id, str(names.get(faction_id, faction_id)))

func _apply_locale() -> void:
	if _locale_applied or loc_table.is_empty():
		return
	var translation := Translation.new()
	translation.locale = "ru"
	for key in loc_table.keys():
		translation.add_message(str(key), str(loc_table[key]))
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale("ru")
	_locale_applied = true
