extends RefCounted

var errors: Array[String] = []
var data: Dictionary = {}
var loc: Dictionary = {}

func validate(bundle: Dictionary) -> Array[String]:
	errors.clear()
	data = bundle
	var raw_loc: Variant = bundle.get("loc", DataLoader.loc_table)
	if typeof(raw_loc) != TYPE_DICTIONARY:
		errors.append("loc_ru.json: ожидается JSON-объект")
		return errors.duplicate()
	loc = raw_loc
	if loc.is_empty():
		errors.append("loc_ru.json: словарь пуст или не читается")
	for key in loc:
		if typeof(key) != TYPE_STRING or str(key).is_empty():
			errors.append("loc_ru.json: пустой или нестроковый ключ")
		if typeof(loc[key]) != TYPE_STRING or str(loc[key]).strip_edges() == "":
			errors.append("loc_ru.json: пустое или нестроковое значение %s" % str(key))

	var raw: Dictionary = bundle.get("raw", DataLoader.raw_data)
	for name in ["goods", "cities", "poi", "statuses", "lore"]:
		var items: Variant = raw.get(name, null)
		if typeof(items) != TYPE_ARRAY:
			errors.append("%s: items должен быть массивом" % name)
			continue
		if (items as Array).is_empty():
			errors.append("%s: items пуст" % name)
			continue
		var seen: Dictionary = {}
		for item in items:
			if typeof(item) != TYPE_DICTIONARY:
				errors.append("%s: элемент должен быть объектом" % name)
				continue
			var id := str(item.get("id", ""))
			if id == "":
				errors.append("%s: пустой id" % name)
			elif seen.has(id):
				errors.append("%s: дубликат id %s" % [name, id])
			seen[id] = true
			_validate_localization(name, item)

	var factions: Dictionary = bundle.get("map_weights", {}).get("factions", {})
	for faction in factions:
		_key("FACTION_%s" % str(faction), "factions")

	for poi in bundle.get("pois", {}).values():
		var choice_ids: Dictionary = {}
		var always_available := false
		for choice in poi.choices:
			if choice_ids.has(choice.id):
				errors.append("POI %s: дубликат выбора %s" % [poi.id, choice.id])
			choice_ids[choice.id] = true
			var condition := str(choice.condition).strip_edges()
			if condition == "" or condition == "true":
				always_available = true
			for effect in choice.effects:
				_effect(effect, "POI %s / %s" % [poi.id, choice.id])
		if not always_available:
			errors.append("POI %s: нужен хотя бы один безусловный выбор" % poi.id)
		for step in poi.steps:
			if typeof(step) != TYPE_DICTIONARY:
				errors.append("POI %s: шаг должен быть объектом" % poi.id)
				continue
			for option in step.get("options", []):
				if typeof(option) == TYPE_DICTIONARY:
					for effect in option.get("effects", []):
						if typeof(effect) == TYPE_DICTIONARY:
							_effect(effect, "POI %s / steps" % poi.id)
	return errors.duplicate()

func _validate_localization(kind: String, item: Dictionary) -> void:
	var id := str(item.get("id", ""))
	var where := "%s/%s" % [kind, id]
	match kind:
		"goods":
			_expected(item, "name_key", "GOOD_%s_NAME" % id, where)
			if item.has("illegal") and typeof(item["illegal"]) != TYPE_BOOL:
				errors.append("%s: illegal должен быть bool" % where)
		"cities":
			_expected(item, "name_key", "CITY_%s_NAME" % id, where)
			var rumors: Variant = item.get("rumors", [])
			var keys: Variant = item.get("rumor_keys", [])
			if typeof(rumors) != TYPE_ARRAY or typeof(keys) != TYPE_ARRAY:
				errors.append("%s: rumors и rumor_keys должны быть массивами" % where)
			elif rumors.size() != keys.size():
				errors.append("%s: число слухов и ключей различается" % where)
			else:
				for i in keys.size():
					var expected := "RUMOR_%s_%d" % [id, i]
					if str(keys[i]) != expected:
						errors.append("%s: ожидается ключ %s" % [where, expected])
					_key(str(keys[i]), where)
		"statuses":
			_expected(item, "name_key", "STATUS_%s_NAME" % id, where)
			_expected(item, "description_key", "STATUS_%s_DESC" % id, where)
		"lore":
			_expected(item, "title_key", "LORE_%s_TITLE" % id, where)
			_expected(item, "text_key", "LORE_%s_TEXT" % id, where)
		"poi":
			_expected(item, "title_key", "POI_%s_TITLE" % id, where)
			_expected(item, "text_key", "POI_%s_TEXT" % id, where)
			var choices: Variant = item.get("choices", [])
			if typeof(choices) != TYPE_ARRAY:
				errors.append("%s: choices должен быть массивом" % where)
				return
			for choice in choices:
				if typeof(choice) != TYPE_DICTIONARY:
					errors.append("%s: выбор должен быть объектом" % where)
					continue
				var cid := str(choice.get("id", ""))
				_expected(choice, "label_key", "POI_%s_CHOICE_%s" % [id, cid], where)
				if str(choice.get("resultText", "")) != "" or choice.has("resultText_key"):
					_expected(choice, "resultText_key", "POI_%s_RESULT_%s" % [id, cid], where)
				_localized_effects(choice.get("effects", []), id, cid, where)

func _localized_effects(effects: Variant, pid: String, cid: String, where: String) -> void:
	if typeof(effects) != TYPE_ARRAY:
		return
	for effect in effects:
		if typeof(effect) != TYPE_DICTIONARY:
			continue
		var kind := str(effect.get("type", ""))
		if kind == "guard_search":
			_expected(effect, "fineText_key", "POI_%s_GUARD_FINE" % pid, where)
			_expected(effect, "cleanText_key", "POI_%s_GUARD_CLEAN" % pid, where)
		elif kind == "random" or kind == "choice":
			var field := "branches" if kind == "random" else "choices"
			var branches: Variant = effect.get(field, [])
			if typeof(branches) != TYPE_ARRAY:
				continue
			for i in branches.size():
				var branch: Variant = branches[i]
				if typeof(branch) != TYPE_DICTIONARY:
					continue
				if str(branch.get("resultText", "")) != "" or branch.has("resultText_key"):
					if kind == "random":
						_expected(branch, "resultText_key", "POI_%s_RANDOM_%s_%d" % [pid, cid, i], where)
					else:
						_key(str(branch.get("resultText_key", "")), where)
				_localized_effects(branch.get("effects", []), pid, cid, where)

func _expected(item: Dictionary, field: String, expected: String, where: String) -> void:
	var value: Variant = item.get(field)
	if typeof(value) != TYPE_STRING or str(value) != expected:
		errors.append("%s: поле %s должно содержать %s" % [where, field, expected])
		return
	_key(str(value), where)

func _key(key: String, where: String) -> void:
	if key == "" or not loc.has(key):
		errors.append("%s: отсутствует перевод %s" % [where, key])

func _number(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))

func _ref(collection: String, value: Variant, where: String) -> void:
	var items: Dictionary = data.get(collection, {})
	if typeof(value) != TYPE_STRING or not items.has(value):
		errors.append("%s: неизвестная ссылка %s в %s" % [where, str(value), collection])

func _positive(effect: Dictionary, field: String, where: String, integer: bool = true) -> void:
	var value: Variant = effect.get(field)
	if not _number(value):
		errors.append("%s: %s должен быть числом" % [where, field])
	elif float(value) <= 0.0 or (integer and float(value) != floor(float(value))):
		errors.append("%s: некорректное значение %s" % [where, field])

func _effect(effect: Dictionary, where: String) -> void:
	var kind := str(effect.get("type", ""))
	match kind:
		"money":
			if not _number(effect.get("delta")):
				errors.append("%s: money.delta должен быть числом" % where)
		"inventory_add", "inventory_remove":
			_ref("goods", effect.get("goodId"), where)
			if effect.has("qty"):
				_positive(effect, "qty", where)
		"inventory_loss_random":
			if effect.has("count"):
				_positive(effect, "count", where)
		"status_add", "status_remove":
			_ref("statuses", effect.get("statusId"), where)
		"lore_unlock":
			_ref("lore", effect.get("loreFragmentId"), where)
		"reputation":
			var factions: Dictionary = data.get("map_weights", {}).get("factions", {})
			if not factions.has(str(effect.get("factionId", ""))) or not _number(effect.get("delta")):
				errors.append("%s: некорректный эффект reputation" % where)
		"price_mod":
			_ref("cities", effect.get("cityId"), where)
			_ref("goods", effect.get("goodId"), where)
			_positive(effect, "value", where, false)
			_positive(effect, "duration", where)
		"guard_search":
			_positive(effect, "baseFine", where, false)
		"random", "choice":
			var field := "branches" if kind == "random" else "choices"
			var branches: Variant = effect.get(field, [])
			if typeof(branches) != TYPE_ARRAY or (branches as Array).is_empty():
				errors.append("%s: %s должен содержать ветки" % [where, kind])
				return
			var total := 0.0
			for branch in branches:
				if typeof(branch) != TYPE_DICTIONARY:
					errors.append("%s: ветка должна быть объектом" % where)
					continue
				if kind == "random":
					var weight: Variant = branch.get("weight", 1)
					if not _number(weight):
						errors.append("%s: вес ветки должен быть числом" % where)
					elif float(weight) < 0.0:
						errors.append("%s: отрицательный вес ветки" % where)
					else:
						total += float(weight)
				elif not ConditionParser.is_valid(str(branch.get("condition", "true"))):
					errors.append("%s: некорректное условие вложенного выбора" % where)
				var nested: Variant = branch.get("effects", [])
				if typeof(nested) != TYPE_ARRAY:
					errors.append("%s: effects ветки должен быть массивом" % where)
					continue
				for child in nested:
					if typeof(child) == TYPE_DICTIONARY:
						_effect(child, where)
					else:
						errors.append("%s: эффект должен быть объектом" % where)
			if kind == "random" and total <= 0.0:
				errors.append("%s: сумма весов random должна быть больше нуля" % where)
		_:
			errors.append("%s: неизвестный эффект %s" % [where, kind])
