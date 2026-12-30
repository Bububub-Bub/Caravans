extends Node

const ContentValidator := preload("res://scripts/data/content_validator.gd")

const REQUIRED_SCHEMA := 2

const KNOWN_EFFECTS := [
	"money", "inventory_add", "inventory_remove", "inventory_loss_random",
	"status_add", "status_remove", "lore_unlock", "reputation", "price_mod",
	"guard_search", "random", "choice",
]
const KINDS := ["buff", "debuff"]
const CATEGORIES := ["history", "factions", "places", "people"]
const POI_SUBTYPES := ["bandit_camp", "guard_post", "ruins", "shrine", "tavern"]

func validate_all(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var goods: Dictionary = data.get("goods", {})
	var cities: Dictionary = data.get("cities", {})
	var pois: Dictionary = data.get("pois", {})
	var statuses: Dictionary = data.get("statuses", {})
	var lore: Dictionary = data.get("lore", {})
	var schemas: Dictionary = data.get("schemas", {})
	var weights: Dictionary = data.get("map_weights", {})

	for path in schemas.keys():
		if int(schemas[path]) != REQUIRED_SCHEMA:
			errors.append("%s: schema_version %d, ожидается %d" % [path, int(schemas[path]), REQUIRED_SCHEMA])

	for good in goods.values():
		_require_str(good, "id", "goods", errors)
		_require_str(good, "name", "goods", errors)
		_require_int(good, "base_price", 1, "goods", errors)
		_require_int(good, "weight", 0, "goods", errors)
		_require_str(good, "category", "goods", errors)

	for city in cities.values():
		_require_str(city, "id", "cities", errors)
		_require_str(city, "name", "cities", errors)
		_require_str(city, "faction", "cities", errors)
		for lid in city.lore_fragment_ids:
			if not lore.has(lid):
				errors.append("город %s ссылается на несуществующий лор %s" % [city.id, lid])
		for gid in city.price_modifiers.keys():
			if not goods.has(gid):
				errors.append("город %s: неизвестный товар %s" % [city.id, gid])

	for poi in pois.values():
		_require_str(poi, "id", "poi", errors)
		_require_str(poi, "title", "poi", errors)
		_require_str(poi, "text", "poi", errors)
		if not POI_SUBTYPES.has(poi.subtype):
			errors.append("POI %s: неизвестный подтип %s" % [poi.id, poi.subtype])
		if poi.lore_fragment_id == "":
			errors.append("POI %s без loreFragmentId" % poi.id)
		elif not lore.has(poi.lore_fragment_id):
			errors.append("POI %s ссылается на несуществующий лор %s" % [poi.id, poi.lore_fragment_id])
		if poi.choices.is_empty():
			errors.append("POI %s без выборов" % poi.id)
		for choice in poi.choices:
			_validate_choice(poi, choice, goods, statuses, errors)
		_validate_steps(poi, goods, statuses, errors)

	for status in statuses.values():
		_require_str(status, "id", "statuses", errors)
		_require_str(status, "name", "statuses", errors)
		if not KINDS.has(status.kind):
			errors.append("статус %s: недопустимый kind %s" % [status.id, status.kind])
		_require_int(status, "duration", 1, "statuses", errors)
		for mod in status.modifiers:
			_require_str_field(mod, "target", "статус %s" % status.id, errors)

	for fragment in lore.values():
		_require_str(fragment, "id", "lore", errors)
		_require_str(fragment, "title", "lore", errors)
		_require_str(fragment, "text", "lore", errors)
		if not CATEGORIES.has(fragment.category):
			errors.append("лор %s: недопустимая категория %s" % [fragment.id, fragment.category])

	_check_arbitrage(goods, cities, errors)
	_check_margins(goods, cities, errors)
	_check_factions(cities, weights, errors)
	_check_balance(weights, errors)
	errors.append_array(ContentValidator.new().validate(data))
	return errors

func _validate_choice(poi, choice, goods: Dictionary, statuses: Dictionary, errors: Array[String]) -> void:
	_require_str(choice, "id", "POI %s" % poi.id, errors)
	_require_str(choice, "label", "POI %s" % poi.id, errors)
	if choice.effects.is_empty():
		errors.append("POI %s / выбор %s: нет эффектов" % [poi.id, choice.id])
	if not ConditionParser.is_valid(choice.condition):
		errors.append("POI %s / выбор %s: невалидное условие '%s'" % [poi.id, choice.id, choice.condition])
	for e in choice.effects:
		_validate_effect(e, "POI %s" % poi.id, goods, statuses, errors)

func _validate_steps(poi, goods: Dictionary, statuses: Dictionary, errors: Array[String]) -> void:
	if poi.steps.is_empty():
		return
	var ids: Dictionary = {}
	for step in poi.steps:
		var sid := str((step as Dictionary).get("step_id", ""))
		if sid == "":
			errors.append("POI %s: шаг без step_id" % poi.id)
			continue
		if ids.has(sid):
			errors.append("POI %s: дубликат step_id %s" % [poi.id, sid])
		ids[sid] = true
	for step in poi.steps:
		var next := str((step as Dictionary).get("next_step_id", ""))
		if next != "" and not ids.has(next):
			errors.append("POI %s: шаг ведёт в несуществующий %s" % [poi.id, next])
		for option in (step as Dictionary).get("options", []):
			if typeof(option) != TYPE_DICTIONARY:
				continue
			var opt_next := str(option.get("next_step_id", ""))
			if opt_next != "" and not ids.has(opt_next):
				errors.append("POI %s: опция ведёт в несуществующий %s" % [poi.id, opt_next])
			for e in option.get("effects", []):
				if typeof(e) == TYPE_DICTIONARY:
					_validate_effect(e, "POI %s" % poi.id, goods, statuses, errors)

func _validate_effect(e: Dictionary, where: String, goods: Dictionary, statuses: Dictionary, errors: Array[String]) -> void:
	var t := str(e.get("type", ""))
	if not KNOWN_EFFECTS.has(t):
		errors.append("%s: неизвестный эффект %s" % [where, t])
		return
	if t == "inventory_add" or t == "inventory_remove":
		var gid := str(e.get("goodId", ""))
		if not goods.has(gid):
			errors.append("%s: неизвестный товар %s" % [where, gid])
	if t == "status_add" or t == "status_remove":
		var sid := str(e.get("statusId", ""))
		if not statuses.has(sid):
			errors.append("%s: неизвестный статус %s" % [where, sid])
	if t == "guard_search":
		if float(e.get("baseFine", 0)) < 1.0:
			errors.append("%s: guard_search без положительного baseFine" % where)
		for key in ["fineStatusId", "cleanStatusId"]:
			var sid2 := str(e.get(key, ""))
			if sid2 != "" and not statuses.has(sid2):
				errors.append("%s: guard_search ссылается на неизвестный статус %s" % [where, sid2])
	if t == "price_mod":
		if str(e.get("cityId", "")) == "":
			errors.append("%s: price_mod без cityId" % where)
		var pgid := str(e.get("goodId", ""))
		if pgid != "" and not goods.has(pgid):
			errors.append("%s: price_mod по неизвестному товару %s" % [where, pgid])

func _require_str(obj, field: String, where: String, errors: Array[String]) -> void:
	_require_str_field(obj, field, where, errors)

func _require_str_field(obj, field: String, where: String, errors: Array[String]) -> void:
	var value: Variant = obj.get(field)
	if value == null or typeof(value) != TYPE_STRING or str(value).strip_edges() == "":
		errors.append("%s: поле '%s' должно быть непустой строкой" % [where, field])

func _require_int(obj, field: String, min_value: int, where: String, errors: Array[String]) -> void:
	var value: Variant = obj.get(field)
	if value == null or (typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT):
		errors.append("%s: поле '%s' должно быть числом" % [where, field])
	elif int(value) < min_value:
		errors.append("%s: поле '%s' меньше %d" % [where, field, min_value])

func _check_arbitrage(goods: Dictionary, cities: Dictionary, errors: Array[String]) -> void:
	for gid in goods.keys():
		var cheap := false
		var pricey := false
		for city in cities.values():
			var m := float(city.price_modifiers.get(gid, 1.0))
			if m < 1.0:
				cheap = true
			if m > 1.2:
				pricey = true
		if not cheap or not pricey:
			errors.append("товар %s без арбитражной вилки между городами" % gid)

func _check_factions(cities: Dictionary, weights: Dictionary, errors: Array[String]) -> void:
	var names: Dictionary = weights.get("factions", {})
	for city in cities.values():
		if not names.has(city.faction):
			errors.append("город %s: фракция %s без имени в factions" % [city.id, city.faction])

func _check_balance(weights: Dictionary, errors: Array[String]) -> void:
	var balance: Dictionary = weights.get("balance", {})
	for key in ["start_money", "inventory_capacity", "target_money", "max_weight", "trade_spread", "price_min"]:
		if not balance.has(key):
			errors.append("balance: отсутствует ключ %s" % key)
	var map_cfg: Dictionary = weights.get("map", {})
	for key in ["layers", "min_nodes", "max_nodes", "max_edges"]:
		if not map_cfg.has(key):
			errors.append("map: отсутствует ключ %s" % key)

func _check_margins(goods: Dictionary, cities: Dictionary, errors: Array[String]) -> void:
	var spread := float(DataLoader.map_weights.get("balance", {}).get("trade_spread", 0.15))
	var floor_price := int(DataLoader.map_weights.get("balance", {}).get("price_min", 1))
	for gid in goods.keys():
		var base := float(goods[gid].base_price)
		var best := 0.0
		for a in cities.values():
			var buy := base * float(a.price_modifiers.get(gid, 1.0)) * (1.0 + spread)
			for b in cities.values():
				if a == b:
					continue
				var sell := base * float(b.price_modifiers.get(gid, 1.0)) * (1.0 - spread)
				best = maxf(best, sell - buy)
		var need := maxf(1.0, base * 0.12)
		if best < need:
			errors.append("товар %s: нет пары город-город с маржой ≥ %.1f (лучшая %.1f)" % [gid, need, best])
