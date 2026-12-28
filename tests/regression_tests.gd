extends RefCounted

const GameState := preload("res://scripts/core/game_state.gd")
const TradeSession := preload("res://scripts/core/trade_session.gd")
const ContentValidator := preload("res://scripts/data/content_validator.gd")

var runner

func run(test_runner) -> void:
	runner = test_runner
	SaveSystem.clear()
	_test_localization()
	_test_economy()
	_test_nested_effects()
	_test_flow()
	_test_journal()
	SaveSystem.clear()
	Game.state = null
	Game.graph = null

func _check(ok: bool, message: String) -> void:
	runner._check(ok, message)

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
		"raw": DataLoader.raw_data,
	}

func _test_localization() -> void:
	var text := FileAccess.get_file_as_string("res://data/loc_ru.json")
	var json := JSON.new()
	_check(json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY, "loc_ru.json читается")
	_check(json.parse("{broken") != OK, "битый JSON отклоняется")
	_check(ContentValidator.new().validate(_bundle()).is_empty(), "локализация и вложенные эффекты корректны")

	var broken := _bundle()
	var loc: Dictionary = DataLoader.loc_table.duplicate(true)
	loc.erase("GOOD_grain_NAME")
	broken["loc"] = loc
	_check(not ContentValidator.new().validate(broken).is_empty(), "отсутствующий перевод обнаружен")

	var duplicate := _bundle()
	var raw: Dictionary = DataLoader.raw_data.duplicate(true)
	raw["goods"].append(raw["goods"][0].duplicate(true))
	duplicate["raw"] = raw
	_check(not ContentValidator.new().validate(duplicate).is_empty(), "дубликат исходного id обнаружен")

func _test_economy() -> void:
	var state := GameState.new()
	state.money = 1000
	var city = DataLoader.cities["city_ironford"]
	state.merchant_stock[city.id] = {"grain": 1}
	_check(EconomySystem.apply_buy("grain", 1, city, state), "прямая покупка со склада")
	_check(int(state.merchant_stock[city.id]["grain"]) == 0, "прямая покупка уменьшает склад")
	var money := state.money
	_check(not EconomySystem.apply_buy("grain", 1, city, state), "прямая покупка без остатка отклонена")
	_check(state.money == money, "отказ не меняет деньги")

	state.merchant_stock[city.id]["salt"] = 1
	var session = TradeSession.new()
	session.setup(state, city, state.merchant_stock[city.id])
	session.add_take("salt")
	state.merchant_stock[city.id]["salt"] = 0
	_check(not session.accept(), "бартер повторно проверяет склад")
	_check(state.inventory_count("salt") == 0 and state.money == money, "отклонённый бартер не меняет состояние")

	EconomySystem.add_price_mod(state, city.id, "grain", 0.00001, 2)
	var grain = DataLoader.goods["grain"]
	_check(EconomySystem.sell_price(grain, city, state) < EconomySystem.buy_price(grain, city, state),
		"спред сохраняется при минимальной цене")

func _test_nested_effects() -> void:
	var state := GameState.new()
	state.inventory_capacity = 0
	var add := {"type": "inventory_add", "goodId": "grain", "qty": 1}
	var random_result := EffectExecutor.execute([
		{"type": "random", "branches": [{"weight": 1, "effects": [add]}]}
	], state)
	var choice_result := EffectExecutor.execute([
		{"type": "choice", "choices": [{"condition": "true", "effects": [add, {"type": "lore_unlock", "loreFragmentId": "lore_bandits_1"}]}]}
	], state)
	_check(random_result["refusals"].has("MSG_NO_SLOTS"), "отказ случайной ветки виден")
	_check(choice_result["refusals"].has("MSG_NO_SLOTS"), "отказ условной ветки виден")
	_check(choice_result["lore_unlocked"].has("lore_bandits_1"), "лор условной ветки возвращается")

func _test_flow() -> void:
	_check(Game.new_game(777), "новый забег")
	if Game.graph == null:
		return
	var final = Game.graph.get_final_node()
	Game.move_to(final.id)
	_check(Game.state.current_node_id == "", "недоступный узел не выбран")

	var start = Game.graph.get_start_nodes()[0]
	start.node_type = "poi"
	start.ref_id = "poi_guard_01"
	start.subtype = "guard_post"
	Game.move_to(start.id)
	_check(Game.state.node_active, "узел открыт")

	Game.state.inventory_add("contraband", 1)
	var poi = DataLoader.pois["poi_guard_01"]
	var show = null
	for choice in poi.choices:
		if choice.id == "show":
			show = choice
	Game.state.money = 10
	_check(Game.choose_poi(show), "выбор POI выполнен")
	_check(Game.state.money == -15, "штраф применён")
	_check(not Game.choose_poi(show), "повторный выбор запрещён")

	_check(Game.continue_game(), "загрузка после выбора")
	_check(Game.state.node_active and Game.state.poi_done, "восстановлен результат POI")
	_check(not Game.state.poi_texts.is_empty(), "восстановлен текст результата")

	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	file.store_string('{"save_version":2,"state":[],"map":{}}')
	file.close()
	_check(not SaveSystem.load_save().is_empty(), "неверная структура основного сейва: взята копия")

	Game.state.inventory.clear()
	Game.leave_node()
	_check(Game.state.ended, "банкротство после события")
	_check(not SaveSystem.has_save(), "завершённый забег удалён из сохранений")

	_check(Game.new_game(778), "новый забег для проверки финала")
	final = Game.graph.get_final_node()
	Game.state.current_node_id = final.id
	Game.state.node_active = true
	Game.state.money = 300
	Game.autosave()
	_check(Game.continue_game() and Game.state.node_active, "финальный город восстановлен")
	Game.leave_node()
	_check(Game.state.ended and not SaveSystem.has_save(), "финал завершает забег")

func _test_journal() -> void:
	SaveSystem.clear()
	Game.state = null
	Game.graph = null
	var journal = (load("res://scenes/journal/JournalScreen.tscn") as PackedScene).instantiate()
	runner.add_child(journal)
	journal.setup({})
	_check(Game.state == null and Game.graph == null, "журнал не создаёт забег")
	_check(not SaveSystem.has_save(), "журнал не создаёт сохранение")
	journal.queue_free()
