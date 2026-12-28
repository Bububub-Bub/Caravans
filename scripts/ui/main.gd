extends Control

const SCREEN_SCENES := {
	"MainMenu": "res://scenes/main/MainMenu.tscn",
	"WorldMap": "res://scenes/map/WorldMap.tscn",
	"CityScreen": "res://scenes/city/CityScreen.tscn",
	"PoiScreen": "res://scenes/poi/PoiScreen.tscn",
	"JournalScreen": "res://scenes/journal/JournalScreen.tscn",
	"ActSummaryScreen": "res://scenes/summary/ActSummaryScreen.tscn",
	"GameOverScreen": "res://scenes/summary/GameOverScreen.tscn", "TradeScreen": "res://scenes/trade/TradeScreen.tscn",
}

var _screens: Control
var _hud: Control

func _ready() -> void:
	_load_locale()
	DataLoader.load_all()
	theme = UiKit.theme()

	_screens = Control.new()
	_screens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screens)
	Router.set_container(_screens)

	for key in SCREEN_SCENES.keys():
		Router.register(str(key), load(str(SCREEN_SCENES[key])))

	_hud = (load("res://scenes/hud/Hud.tscn") as PackedScene).instantiate()
	add_child(_hud)
	_hud.visible = false

	EventBus.node_resolved.connect(_on_node_resolved)
	EventBus.act_finished.connect(_on_act_finished)
	EventBus.game_over.connect(_on_game_over)
	EventBus.lore_unlocked.connect(_on_lore_unlocked)
	Router.screen_changed.connect(_on_screen_changed)

	Router.push("MainMenu")

func _load_locale() -> void:
	var text := FileAccess.get_file_as_string("res://data/loc_ru.json")
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("main: не загружена локализация")
		return
	var translation := Translation.new()
	translation.locale = "ru"
	for key in (parsed as Dictionary).keys():
		translation.add_message(str(key), str((parsed as Dictionary)[key]))
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale("ru")

func _on_screen_changed(_screen_name: String) -> void:
	_hud.visible = Game.state != null

func _on_node_resolved(_node_id: String, result: Dictionary) -> void:
	match str(result.get("node_type", "")):
		"city":
			Router.push("CityScreen", {"city_id": str(result.get("ref_id", ""))})
		"poi":
			Router.push("PoiScreen", {"poi_id": str(result.get("ref_id", ""))})

func _on_act_finished(summary: Dictionary) -> void:
	Router.push("ActSummaryScreen", summary)

func _on_game_over(_reason: String) -> void:
	Router.push("GameOverScreen")

func _on_lore_unlocked(_lore_id: String) -> void:
	UiKit.toast(self, tr("TOAST_LORE"))

func _unhandled_input(event: InputEvent) -> void:
	if Game.state == null:
		return
	var current := Router.current_name()
	if current == "ActSummaryScreen" or current == "GameOverScreen":
		return
	if event.is_action_pressed("open_journal"):
		if current == "JournalScreen":
			Router.pop()
		else:
			Router.push("JournalScreen")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back"):
		if current == "JournalScreen" or current == "TradeScreen":
			Router.pop()
			get_viewport().set_input_as_handled()
