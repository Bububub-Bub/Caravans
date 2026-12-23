extends Control

const GoodDef := preload("res://scripts/data/good_def.gd")
const StatusDef := preload("res://scripts/data/status_def.gd")

var _money_label: Label
var _slots_label: Label
var _status_bar: HBoxContainer
var _inventory_panel: PopupPanel
var _inventory_grid: GridContainer

func _ready() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(24, 18)
	top.add_theme_constant_override("separation", 16)
	add_child(top)

	_money_label = UiKit.label("", UiKit.ACCENT, 24)
	top.add_child(_money_label)

	var inventory_button := UiKit.button(tr("HUD_INVENTORY"))
	inventory_button.pressed.connect(_toggle_inventory)
	top.add_child(inventory_button)

	var journal_button := UiKit.button(tr("HUD_JOURNAL"))
	journal_button.pressed.connect(func() -> void: Router.push("JournalScreen"))
	top.add_child(journal_button)

	_slots_label = UiKit.label("", UiKit.MUTED, 16)
	top.add_child(_slots_label)

	_status_bar = HBoxContainer.new()
	_status_bar.position = Vector2(24, 76)
	_status_bar.add_theme_constant_override("separation", 8)
	add_child(_status_bar)

	_inventory_panel = PopupPanel.new()
	add_child(_inventory_panel)
	_inventory_grid = GridContainer.new()
	_inventory_grid.columns = 4
	_inventory_grid.add_theme_constant_override("h_separation", 6)
	_inventory_grid.add_theme_constant_override("v_separation", 6)
	_inventory_panel.add_child(_inventory_grid)

	EventBus.money_changed.connect(_on_money_changed)
	EventBus.inventory_changed.connect(_refresh_inventory)
	EventBus.status_added.connect(_refresh_statuses)
	EventBus.status_expired.connect(_refresh_statuses)
	_refresh_all()

func _refresh_all() -> void:
	if Game.state == null:
		_money_label.text = ""
		return
	_on_money_changed(Game.state.money)
	_refresh_inventory()
	_refresh_statuses()

func _on_money_changed(value: int) -> void:
	_money_label.text = "%s: %d" % [tr("HUD_MONEY"), value]
	_money_label.add_theme_color_override("font_color", UiKit.DEBUFF if value < 0 else UiKit.ACCENT)

func _toggle_inventory() -> void:
	if _inventory_panel.visible:
		_inventory_panel.hide()
	else:
		_refresh_inventory()
		_inventory_panel.popup_centered(Vector2i(520, 320))

func _refresh_inventory() -> void:
	for child in _inventory_grid.get_children():
		child.queue_free()
	if Game.state == null:
		return
	_slots_label.text = "%s: %d" % [tr("HUD_SLOTS_FREE"), Game.state.inventory_free_slots()]
	var slots := Game.state.inventory
	for i in Game.state.inventory_capacity:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(110, 90)
		_inventory_grid.add_child(panel)
		if i >= slots.size():
			panel.modulate = Color(1, 1, 1, 0.35)
			continue
		var slot: Dictionary = slots[i]
		var box := VBoxContainer.new()
		panel.add_child(box)
		box.add_child(UiKit.good_icon(str(slot.get("goodId", "")), 36))
		var def: GoodDef = DataLoader.goods.get(str(slot.get("goodId", "")))
		var good_name := def.name if def != null else str(slot.get("goodId", ""))
		box.add_child(UiKit.label("%s ×%d" % [good_name, int(slot.get("qty", 0))], UiKit.TEXT, 14))

func _refresh_statuses() -> void:
	for child in _status_bar.get_children():
		child.queue_free()
	if Game.state == null:
		return
	for entry in Game.state.statuses:
		var sid := str(entry.get("statusId", ""))
		var def: StatusDef = DataLoader.statuses.get(sid)
		if def == null:
			continue
		var panel := PanelContainer.new()
		panel.tooltip_text = "%s\n%s" % [def.description, tr("STATUS_REMAINING")]
		var color := UiKit.BUFF if def.kind == "buff" else UiKit.DEBUFF
		var style := StyleBoxFlat.new()
		style.bg_color = color.darkened(0.55)
		style.set_corner_radius_all(4)
		panel.add_theme_stylebox_override("panel", style)
		var row := HBoxContainer.new()
		panel.add_child(row)
		row.add_child(UiKit.status_icon(sid, 24))
		row.add_child(UiKit.label(str(entry.get("remaining", 0)), color, 16))
		_status_bar.add_child(panel)