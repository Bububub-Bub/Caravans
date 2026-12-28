extends Node

var _runner = null
var _checks: int = 0
var _failures: int = 0
var _table: Dictionary = {}

func _ready() -> void:
	run(null)
	print("LocTest: проверок %d, провалов %d" % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func run(test_runner) -> void:
	_runner = test_runner
	_checks = 0
	_failures = 0
	DataLoader.load_all()
	var text := ""
	var exists := FileAccess.file_exists("res://data/loc_ru.json")
	_check(exists, "data/loc_ru.json существует")
	if exists:
		text = FileAccess.get_file_as_string("res://data/loc_ru.json")
	var parsed := _parse(text)
	for error in parsed["errors"]:
		_check(false, str(error))
	_check((parsed["errors"] as Array).is_empty(), "loc_ru.json читается и имеет правильную структуру")
	_test_negative_dictionary()
	if not (parsed["errors"] as Array).is_empty():
		return
	_table = parsed["data"]
	_check(_table == DataLoader.loc_table, "DataLoader.loc_table совпадает с файлом")

	var content: Dictionary = {}
	for collection in ["goods", "cities", "poi", "statuses", "lore"]:
		var path := "res://data/%s.json" % collection
		var json := JSON.new()
		var ok := FileAccess.file_exists(path)
		if ok:
			ok = json.parse(FileAccess.get_file_as_string(path)) == OK
		if ok:
			ok = typeof(json.data) == TYPE_DICTIONARY
		if ok:
			ok = typeof((json.data as Dictionary).get("items")) == TYPE_ARRAY
		_check(ok, "%s содержит массив items" % path)
		if ok:
			content[collection] = json.data["items"]

	var errors := _content_errors(content, _table)
	for error in errors:
		_check(false, error)
	_check(errors.is_empty(), "все ключи контента заполнены и имеют переводы")

	_test_loaded_content(content)
	_test_ui()
	_test_resolution()
	_test_negative_content(content)

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	if _runner != null:
		_runner._check(ok, "Локализация: " + message)
	elif not ok:
		print("FAIL: " + message)

func _parse(text: String) -> Dictionary:
	var errors: Array[String] = []
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("loc_ru.json: ошибка JSON, строка %d: %s" % [json.get_error_line(), json.get_error_message()])
		return {"errors": errors, "data": {}}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("loc_ru.json: ожидается JSON-объект")
		return {"errors": errors, "data": {}}
	var table: Dictionary = json.data
	if table.is_empty():
		errors.append("loc_ru.json: словарь пуст")
	for key in table:
		if typeof(key) != TYPE_STRING or str(key).strip_edges() == "":
			errors.append("loc_ru.json: пустой или нестроковый ключ")
		if typeof(table[key]) != TYPE_STRING or str(table[key]).strip_edges() == "":
			errors.append("loc_ru.json: пустое или нестроковое значение %s" % str(key))
	for key in _duplicate_keys(text):
		errors.append("loc_ru.json: повторяющийся ключ %s" % key)
	return {"errors": errors, "data": table}

func _duplicate_keys(text: String) -> Array[String]:
	var duplicates: Array[String] = []
	var seen: Dictionary = {}
	var i := 0
	while i < text.length():
		if text[i] != "\"":
			i += 1
			continue
		var start := i
		i += 1
		while i < text.length():
			if text[i] == "\\":
				i += 2
				continue
			if text[i] == "\"":
				break
			i += 1
		if i >= text.length():
			break
		var token := text.substr(start, i - start + 1)
		i += 1
		var next := i
		while next < text.length() and text[next] in [" ", "\t", "\r", "\n"]:
			next += 1
		if next < text.length() and text[next] == ":":
			var json := JSON.new()
			if json.parse("[" + token + "]") == OK:
				var key := str((json.data as Array)[0])
				if seen.has(key):
					duplicates.append(key)
				seen[key] = true
	return duplicates

func _test_negative_dictionary() -> void:
	var cases := {
		"битый JSON": "{broken",
		"массив": "[]",
		"пустой объект": "{}",
		"пустой ключ": "{\"\": \"текст\"}",
		"пустое значение": "{\"A\": \"  \"}",
		"нестроковое значение": "{\"A\": 1}",
		"повторяющийся ключ": "{\"A\": \"один\", \"A\": \"два\"}",
	}
	for case_name in cases:
		var result := _parse(str(cases[case_name]))
		_check(not (result["errors"] as Array).is_empty(), "отклоняется: " + str(case_name))
	var valid := _parse("{\"A\": \"текст: \\\"A\\\": да\", \"B\": \"текст\"}")
	_check((valid["errors"] as Array).is_empty(), "корректный словарь с кавычками принимается")

func _content_errors(content: Dictionary, table: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for collection in ["goods", "cities", "poi", "statuses", "lore"]:
		var items: Array = content.get(collection, [])
		if items.is_empty():
			errors.append("%s: нет данных для проверки локализации" % collection)
		for item in items:
			if typeof(item) != TYPE_DICTIONARY:
				errors.append("%s: элемент должен быть объектом" % collection)
				continue
			var id := str(item.get("id", ""))
			var where := "%s/%s" % [collection, id]
			match collection:
				"goods":
					_field(item, "name", "GOOD_%s_NAME" % id, where, table, errors)
				"cities":
					_field(item, "name", "CITY_%s_NAME" % id, where, table, errors)
					var rumors: Variant = item.get("rumors", [])
					var keys: Variant = item.get("rumor_keys", [])
					if typeof(rumors) != TYPE_ARRAY or typeof(keys) != TYPE_ARRAY:
						errors.append("%s: rumors и rumor_keys должны быть массивами" % where)
					elif rumors.size() != keys.size():
						errors.append("%s: число слухов и ключей различается" % where)
					else:
						for i in keys.size():
							_reference(keys[i], "RUMOR_%s_%d" % [id, i], str(rumors[i]), where, table, errors)
				"statuses":
					_field(item, "name", "STATUS_%s_NAME" % id, where, table, errors)
					_field(item, "description", "STATUS_%s_DESC" % id, where, table, errors)
				"lore":
					_field(item, "title", "LORE_%s_TITLE" % id, where, table, errors)
					_field(item, "text", "LORE_%s_TEXT" % id, where, table, errors)
				"poi":
					_field(item, "title", "POI_%s_TITLE" % id, where, table, errors)
					_field(item, "text", "POI_%s_TEXT" % id, where, table, errors)
					var choices: Variant = item.get("choices", [])
					if typeof(choices) != TYPE_ARRAY:
						errors.append("%s: choices должен быть массивом" % where)
						continue
					for choice in choices:
						if typeof(choice) != TYPE_DICTIONARY:
							errors.append("%s: выбор должен быть объектом" % where)
							continue
						var cid := str(choice.get("id", ""))
						_field(choice, "label", "POI_%s_CHOICE_%s" % [id, cid], where, table, errors)
						_optional(choice, "resultText", "POI_%s_RESULT_%s" % [id, cid], where, table, errors)
						_effects(choice.get("effects", []), id, cid, where, table, errors)
	var factions: Dictionary = DataLoader.map_weights.get("factions", {})
	for faction in factions:
		var key := "FACTION_%s" % str(faction)
		_reference(key, key, str(factions[faction]), "factions", table, errors)
	return errors

func _field(item: Dictionary, field: String, expected: String, where: String, table: Dictionary, errors: Array[String]) -> void:
	_reference(item.get(field + "_key"), expected, str(item.get(field, "")), where, table, errors)

func _optional(item: Dictionary, field: String, expected: String, where: String, table: Dictionary, errors: Array[String]) -> void:
	if str(item.get(field, "")) != "" or item.has(field + "_key"):
		_field(item, field, expected, where, table, errors)

func _reference(key: Variant, expected: String, fallback: String, where: String, table: Dictionary, errors: Array[String]) -> void:
	if typeof(key) != TYPE_STRING or str(key).strip_edges() == "":
		errors.append("%s: не задан ключ, ожидается %s" % [where, expected])
		return
	if expected != "" and str(key) != expected:
		errors.append("%s: ключ %s, ожидается %s" % [where, str(key), expected])
	if not table.has(key) or typeof(table[key]) != TYPE_STRING:
		errors.append("%s: отсутствует перевод %s" % [where, str(key)])
		return
	var value: String = table[key]
	if value.strip_edges() == "":
		errors.append("%s: пустой перевод %s" % [where, str(key)])
	elif fallback != "" and value != fallback:
		errors.append("%s: перевод %s отличается от резервного текста" % [where, str(key)])

func _effects(effects: Variant, pid: String, cid: String, where: String, table: Dictionary, errors: Array[String]) -> void:
	if typeof(effects) != TYPE_ARRAY:
		errors.append("%s: effects должен быть массивом" % where)
		return
	for effect in effects:
		if typeof(effect) != TYPE_DICTIONARY:
			errors.append("%s: эффект должен быть объектом" % where)
			continue
		var kind := str(effect.get("type", ""))
		if kind == "guard_search":
			_field(effect, "fineText", "POI_%s_GUARD_FINE" % pid, where, table, errors)
			_field(effect, "cleanText", "POI_%s_GUARD_CLEAN" % pid, where, table, errors)
			var fine_key := str(effect.get("fineText_key", ""))
			if not str(table.get(fine_key, "")).contains("{fine}"):
				errors.append("%s: в переводе штрафа нет {fine}" % where)
		elif kind == "random" or kind == "choice":
			var field := "branches" if kind == "random" else "choices"
			var branches: Variant = effect.get(field, [])
			if typeof(branches) != TYPE_ARRAY:
				errors.append("%s: %s должен быть массивом" % [where, field])
				continue
			for i in branches.size():
				var branch: Variant = branches[i]
				if typeof(branch) != TYPE_DICTIONARY:
					errors.append("%s: ветка должна быть объектом" % where)
					continue
				var expected := ""
				if kind == "random":
					expected = "POI_%s_RANDOM_%s_%d" % [pid, cid, i]
				_optional(branch, "resultText", expected, where, table, errors)
				_effects(branch.get("effects", []), pid, cid, where, table, errors)

func _resolved(key: Variant, fallback: Variant, where: String) -> void:
	var k := str(key)
	var exists := k != "" and _table.has(k)
	_check(exists, "%s: загружен ключ %s" % [where, k])
	if not exists:
		return
	var actual: String = DataLoader.loc(k, "__fallback__")
	_check(actual == str(_table[k]), "%s: DataLoader.loc(%s)" % [where, k])
	if str(fallback) != "":
		_check(actual == str(fallback), "%s: резервный текст %s" % [where, k])

func _test_loaded_content(content: Dictionary) -> void:
	for good in DataLoader.goods.values():
		_resolved(good.name_key, good.name, "товар " + str(good.id))
	for city in DataLoader.cities.values():
		_resolved(city.name_key, city.name, "город " + str(city.id))
		_check(city.rumors.size() == city.rumor_keys.size(), "слухи города " + str(city.id))
		for i in mini(city.rumors.size(), city.rumor_keys.size()):
			_resolved(city.rumor_keys[i], city.rumors[i], "слух " + str(city.id))
		var faction: String = DataLoader.faction_name(city.faction)
		_check(faction == str(_table.get("FACTION_" + str(city.faction), "")), "фракция " + str(city.faction))
	for status in DataLoader.statuses.values():
		_resolved(status.name_key, status.name, "статус " + str(status.id))
		_resolved(status.description_key, status.description, "описание " + str(status.id))
	for fragment in DataLoader.lore.values():
		_resolved(fragment.title_key, fragment.title, "лор " + str(fragment.id))
		_resolved(fragment.text_key, fragment.text, "текст лора " + str(fragment.id))
	for poi in DataLoader.pois.values():
		_resolved(poi.title_key, poi.title, "POI " + str(poi.id))
		_resolved(poi.text_key, poi.text, "текст POI " + str(poi.id))
		for choice in poi.choices:
			_resolved(choice.label_key, choice.label, "выбор " + str(poi.id))
			if choice.result_text != "" or choice.result_text_key != "":
				_resolved(choice.result_text_key, choice.result_text, "результат " + str(poi.id))
	for collection in content:
		var loaded_name: String = "pois" if collection == "poi" else str(collection)
		var loaded: Dictionary = DataLoader.get(loaded_name)
		_check(loaded.size() == (content[collection] as Array).size(), "загружена вся коллекция " + str(collection))

func _test_ui() -> void:
	var keys: Dictionary = {}
	_scan("res://scripts", keys)
	for category in ["history", "factions", "places", "people"]:
		keys["CAT_" + category] = "журнал"
	keys["NODE_CITY"] = "карта"
	for poi in DataLoader.pois.values():
		keys["NODE_" + str(poi.subtype)] = "карта"
	for key in ["SUMMARY_NEUTRAL", "SUMMARY_WIN", "SUMMARY_LOSE", "CITY_MARKET", "CITY_REP", "CITY_REST", "CITY_RUMORS"]:
		keys[key] = "интерфейс"
	var balance: Dictionary = DataLoader.map_weights.get("balance", {})
	for level in range(int(balance.get("rep_min", -2)), int(balance.get("rep_max", 2)) + 1):
		keys["REP_%d" % level] = "репутация"

	var previous_locale: String = TranslationServer.get_locale()
	var translation := Translation.new()
	translation.locale = "ru"
	for key in _table:
		translation.add_message(str(key), str(_table[key]))
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale("ru")
	for key in keys:
		var exists := _table.has(key)
		_check(exists, "%s: отсутствует перевод интерфейса %s" % [str(keys[key]), str(key)])
		if exists:
			var translated: String = tr(str(key))
			_check(translated == str(_table[key]), "tr(%s)" % str(key))
	TranslationServer.remove_translation(translation)
	TranslationServer.set_locale(previous_locale)

func _scan(path: String, keys: Dictionary) -> void:
	var dir := DirAccess.open(path)
	_check(dir != null, "читается каталог " + path)
	if dir == null:
		return
	var direct := RegEx.new()
	direct.compile("\\btr\\(\\s*\"([^\"]+)\"\\s*\\)")
	var messages := RegEx.new()
	messages.compile("\"(MSG_[A-Z0-9_]+)\"")
	for file in dir.get_files():
		if not file.ends_with(".gd"):
			continue
		var full := path.path_join(file)
		var source := FileAccess.get_file_as_string(full)
		for regex in [direct, messages]:
			for found in regex.search_all(source):
				keys[found.get_string(1)] = full
	for subdir in dir.get_directories():
		_scan(path.path_join(subdir), keys)

func _test_resolution() -> void:
	var original: Dictionary = DataLoader.loc_table
	var changed: Dictionary = original.duplicate(true)
	changed["GOOD_grain_NAME"] = "Тестовое название товара"
	changed["FACTION_guild_merchants"] = "Тестовое название фракции"
	changed.erase("GOOD_salt_NAME")
	DataLoader.loc_table = changed

	var preferred: String = DataLoader.loc("GOOD_grain_NAME", "Резерв")
	var fallback: String = DataLoader.loc("GOOD_salt_NAME", "Резерв")
	var missing: String = DataLoader.loc("GOOD_salt_NAME")
	var empty: String = DataLoader.loc("", "Резерв")
	var faction: String = DataLoader.faction_name("guild_merchants")
	DataLoader.loc_table = original

	_check(preferred == "Тестовое название товара", "перевод имеет приоритет над резервным текстом")
	_check(fallback == "Резерв", "при отсутствии перевода возвращается резервный текст")
	_check(missing == "GOOD_salt_NAME", "без перевода и резерва возвращается ключ")
	_check(empty == "Резерв", "пустой ключ возвращает резервный текст")
	_check(faction == "Тестовое название фракции", "название фракции берётся из словаря")
	_check(DataLoader.loc_table == _table, "словарь восстановлен после проверки")

func _bundle() -> Dictionary:
	return {
		"goods": DataLoader.goods,
		"cities": DataLoader.cities,
		"pois": DataLoader.pois,
		"statuses": DataLoader.statuses,
		"lore": DataLoader.lore,
		"schemas": DataLoader.schemas,
		"map_weights": DataLoader.map_weights,
		"loc": DataLoader.loc_table,
	}

func _test_negative_content(content: Dictionary) -> void:
	var baseline: Array[String] = DataValidator.validate_all(_bundle())
	_check(baseline.is_empty(), "валидатор принимает текущую локализацию")
	var keys := [
		"GOOD_grain_NAME",
		"CITY_city_ironford_NAME",
		"RUMOR_city_saltport_0",
		"FACTION_guild_merchants",
		"STATUS_patrol_DESC",
		"LORE_lore_bandits_1_TEXT",
		"POI_poi_bandit_01_TITLE",
		"POI_poi_bandit_01_CHOICE_pay",
		"POI_poi_bandit_01_RESULT_pay",
		"POI_poi_bandit_01_RANDOM_fight_0",
		"POI_poi_guard_01_GUARD_FINE",
		"POI_poi_guard_01_GUARD_CLEAN",
	]
	for key in keys:
		var table: Dictionary = _table.duplicate(true)
		table.erase(key)
		var errors := _content_errors(content, table)
		_check(not errors.is_empty(), "тест обнаруживает отсутствие " + key)
		var bundle := _bundle()
		bundle["loc"] = table
		var validation: Array[String] = DataValidator.validate_all(bundle)
		_check(not validation.is_empty(), "валидатор обнаруживает отсутствие " + key)

	if not content.has("goods") or (content["goods"] as Array).is_empty():
		return
	for mode in ["missing", "empty"]:
		var changed: Dictionary = content.duplicate(true)
		var good: Variant = changed["goods"][0]
		if typeof(good) != TYPE_DICTIONARY:
			continue
		if mode == "missing":
			good.erase("name_key")
		else:
			good["name_key"] = ""
		_check(not _content_errors(changed, _table).is_empty(), "обнаружен отсутствующий или пустой name_key: " + mode)
