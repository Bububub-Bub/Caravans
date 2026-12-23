extends Node

const GoodDef := preload("res://scripts/data/good_def.gd")
const CityDef := preload("res://scripts/data/city_def.gd")
const PoiDef := preload("res://scripts/data/poi_def.gd")
const StatusDef := preload("res://scripts/data/status_def.gd")
const LoreDef := preload("res://scripts/data/lore_def.gd")

var goods: Dictionary = {}
var cities: Dictionary = {}
var pois: Dictionary = {}
var statuses: Dictionary = {}
var lore: Dictionary = {}
var map_weights: Dictionary = {}
var loaded: bool = false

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

	for d in _read_array("res://data/goods.json"):
		var g = GoodDef.new()
		g.apply_dict(d)
		goods[g.id] = g
	for d in _read_array("res://data/cities.json"):
		var c = CityDef.new()
		c.apply_dict(d)
		cities[c.id] = c
	for d in _read_array("res://data/poi.json"):
		var p = PoiDef.new()
		p.apply_dict(d)
		pois[p.id] = p
	for d in _read_array("res://data/statuses.json"):
		var s = StatusDef.new()
		s.apply_dict(d)
		statuses[s.id] = s
	for d in _read_array("res://data/lore.json"):
		var l = LoreDef.new()
		l.apply_dict(d)
		lore[l.id] = l

	var w: Variant = _read_json("res://data/map_weights.json")
	map_weights = w if typeof(w) == TYPE_DICTIONARY else {}
	loaded = true

	var errors := DataValidator.validate_all({
		"goods": goods, "cities": cities, "pois": pois,
		"statuses": statuses, "lore": lore,
	})
	for e in errors:
		push_error("DataValidator: %s" % e)

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: нет файла %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("DataLoader: битый JSON %s" % path)
	return parsed

func _read_array(path: String) -> Array:
	var v: Variant = _read_json(path)
	if typeof(v) == TYPE_ARRAY:
		return v
	push_error("DataLoader: ожидался массив в %s" % path)
	return []