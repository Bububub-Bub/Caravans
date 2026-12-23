extends Control
## Экран поражения (T3.13).

func setup(_params: Dictionary = {}) -> void:
	var box := UiKit.screen(self)
	box.add_child(UiKit.title(tr("GAMEOVER_TITLE"), 48))
	box.add_child(UiKit.label(tr("GAMEOVER_TEXT"), UiKit.DEBUFF, 20, true))
	var to_menu := UiKit.button(tr("MENU_BACK"))
	to_menu.pressed.connect(func() -> void:
		SaveSystem.clear()
		Game.state = null
		Game.graph = null
		Router.replace("MainMenu"))
	box.add_child(to_menu)
