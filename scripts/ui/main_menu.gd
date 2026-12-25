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

func _on_new_game() -> void:
	SaveSystem.clear()
	Game.new_game(randi())
	Router.replace("WorldMap")

func _on_continue() -> void:
	if Game.continue_game():
		Router.replace("WorldMap")
	else:
		_show_corrupt_dialog()

func _on_journal() -> void:
	Router.push("JournalScreen")

func _on_quit() -> void:
	get_tree().quit()

func _show_corrupt_dialog() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = tr("SAVE_CORRUPT_TITLE")
	dialog.dialog_text = tr("SAVE_CORRUPT_TEXT")
	dialog.confirmed.connect(_on_corrupt_confirmed)
	add_child(dialog)
	dialog.popup_centered()

func _on_corrupt_confirmed() -> void:
	SaveSystem.clear()
	Game.new_game(randi())
	Router.replace("WorldMap")
