extends Control

const LoreDef := preload("res://scripts/data/lore_def.gd")

const CATEGORIES := ["history", "factions", "places", "people"]

var _progress: Label
var _detail: Label

func setup(_params: Dictionary = {}) -> void:
	var box := UiKit.screen(self)
	box.add_child(UiKit.title(tr("JOURNAL_TITLE"), 40))
	_progress = UiKit.label("", UiKit.MUTED, 16)
	box.add_child(_progress)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(900, 460)
	box.add_child(tabs)
	for category in CATEGORIES:
		var scroll := ScrollContainer.new()
		scroll.name = "Tab%s" % category
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		tabs.add_child(scroll)
		tabs.set_tab_title(tabs.get_tab_count() - 1, tr("CAT_%s" % category))
		var entries := LoreSystem.get_by_category(Game.state, category)
		if entries.is_empty():
			list.add_child(UiKit.label(tr("JOURNAL_EMPTY"), UiKit.MUTED, 16))
			continue
		for def in entries:
			var button := UiKit.button(DataLoader.loc(def.title_key, def.title))
			button.pressed.connect(_show_detail.bind(def))
			list.add_child(button)

	_detail = UiKit.label("", UiKit.TEXT, 18, true)
	box.add_child(_detail)

	var back := UiKit.button(tr("JOURNAL_BACK"))
	back.pressed.connect(func() -> void: Router.pop())
	box.add_child(back)

	_refresh_progress()
	EventBus.lore_unlocked.connect(_on_lore)

func _on_lore(_id: String) -> void:
	_refresh_progress()

func _refresh_progress() -> void:
	if Game.state == null:
		_progress.text = ""
		return
	_progress.text = "%s: %d / %d" % [tr("JOURNAL_PROGRESS"), Game.state.lore_discovered.size(), DataLoader.lore.size()]

func _show_detail(def: LoreDef) -> void:
	_detail.text = "%s\n\n%s" % [DataLoader.loc(def.title_key, def.title), DataLoader.loc(def.text_key, def.text)]
