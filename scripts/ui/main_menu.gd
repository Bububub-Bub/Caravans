extends Control

func setup(_params: Dictionary = {}) -> void:
	var box := UiKit.screen(self)
	box.add_child(UiKit.title(tr("MENU_TITLE"), 56))
	box.add_child(UiKit.label(tr("MENU_SUBTITLE"), UiKit.MUTED))

	var new_game := UiKit.button(tr("MENU_NEW_GAME"))
	new_game.pressed.connect(_on_new_game)
	box.add_child(new_game)

	var cont := UiKit.button(tr("MENU_CONTINUE"))
	cont.disabled = not SaveSystem.has_save()
	cont.pressed.connect(_on_continue)
	box.add_child(cont)

	var journal := UiKit.button(tr("MENU_JOURNAL"))
	journal.pressed.connect(_on_journal)
	box.add_child(journal)

	var quit := UiKit.button(tr("MENU_QUIT"))
	quit.pressed.connect(_on_quit)
	box.add_child(quit)

func _on_journal() -> void:
	Router.push("JournalScreen")

func _on_quit() -> void:
	get_tree().quit()

func _on_new_game() -> void:
	if Game.new_game(_next_seed()):
		Router.replace("WorldMap")
	else:
		UiKit.toast(self, tr("MSG_MAP_FAILED"))

func _on_continue() -> void:
	if not Game.continue_game():
		_show_corrupt_dialog()
		return
	Router.replace("WorldMap")
	Game.resume_loaded()
	if Game.state == null or Game.state.ended:
		return
	if Game.state.node_active:
		var node = Game.graph.get_node_by_id(Game.state.current_node_id)
		if node != null:
			if node.node_type == "city":
				Router.push("CityScreen", {"city_id": node.ref_id})
			elif node.node_type == "poi":
				Router.push("PoiScreen", {"poi_id": node.ref_id})

func _next_seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var value := arg.trim_prefix("--seed=")
			if value.is_valid_int():
				return int(value)
	return randi()

func _show_corrupt_dialog() -> void:
	var dialog := AcceptDialog.new()
	if SaveSystem.last_error == "unsupported":
		dialog.title = tr("SAVE_UNSUPPORTED_TITLE")
		dialog.dialog_text = tr("SAVE_UNSUPPORTED_TEXT")
	else:
		SaveSystem.clear()
		dialog.title = tr("SAVE_CORRUPT_TITLE")
		dialog.dialog_text = tr("SAVE_CORRUPT_TEXT")
	dialog.ok_button_text = tr("TUTORIAL_OK")
	add_child(dialog)
	dialog.confirmed.connect(func() -> void: Router.replace("MainMenu"))
	dialog.canceled.connect(func() -> void: Router.replace("MainMenu"))
	dialog.popup_centered()
