extends Control
## Итоги акта и условие победы/поражения (T8.9, T8.10).

func setup(summary: Dictionary) -> void:
	var box := UiKit.screen(self)
	box.add_child(UiKit.title(tr("SUMMARY_TITLE"), 44))

	var target := int(summary.get("target", 300))
	var end_money := int(summary.get("end_money", 0))
	var outcome_key := "SUMMARY_NEUTRAL"
	if end_money >= target:
		outcome_key = "SUMMARY_WIN"
	elif end_money < 0:
		outcome_key = "SUMMARY_LOSE"
	box.add_child(UiKit.label(tr(outcome_key), UiKit.ACCENT, 28))

	box.add_child(UiKit.label("%s: %d" % [tr("SUMMARY_START"), int(summary.get("start_money", 0))]))
	box.add_child(UiKit.label("%s: %d" % [tr("SUMMARY_END"), end_money]))
	box.add_child(UiKit.label("%s: %d" % [tr("SUMMARY_PROFIT"), int(summary.get("profit", 0))]))
	box.add_child(UiKit.label("%s: %d / %d" % [tr("SUMMARY_LORE"), int(summary.get("lore", 0)), int(summary.get("lore_total", 0))]))
	box.add_child(UiKit.label("%s: %d" % [tr("SUMMARY_VISITED"), int(summary.get("visited", 0))]))

	var seed_text := str(int(summary.get("seed", 0)))
	var seed_row := UiKit.label("%s: %s" % [tr("SUMMARY_SEED"), seed_text])
	seed_row.mouse_filter = Control.MOUSE_FILTER_STOP
	seed_row.tooltip_text = tr("SUMMARY_SEED_COPY")
	seed_row.gui_input.connect(_on_seed_input.bind(seed_text))
	box.add_child(seed_row)
	var to_menu := UiKit.button(tr("MENU_BACK"))
	to_menu.pressed.connect(_to_menu)
	box.add_child(to_menu)

func _to_menu() -> void:
	SaveSystem.clear()
	Game.state = null
	Game.graph = null
	Router.replace("MainMenu")

func _on_seed_input(event: InputEvent, seed_text: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		DisplayServer.clipboard_set(seed_text)
		UiKit.toast(self, tr("SUMMARY_SEED_COPIED"))
