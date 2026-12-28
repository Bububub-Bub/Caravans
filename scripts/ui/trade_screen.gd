extends Control

const TradeSession := preload("res://scripts/core/trade_session.gd")
const CityDef := preload("res://scripts/data/city_def.gd")
const GoodDef := preload("res://scripts/data/good_def.gd")

var _session: TradeSession
var _city: CityDef
var _player_grid: GridContainer
var _merchant_grid: GridContainer
var _give_list: VBoxContainer
var _take_list: VBoxContainer
var _balance: Label
var _accept: Button
var _weight: Label
var _reason: Label

func setup(params: Dictionary) -> void:
	_city = DataLoader.cities.get(str(params.get("city_id", "")))
	if _city == null:
		return
	_session = TradeSystem.open(Game.state, _city)

	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 110)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	column.add_child(UiKit.title("%s — %s" % [tr("TRADE_TITLE"), DataLoader.loc(_city.name_key, _city.name)], 30))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)

	var left := _column(row, tr("TRADE_YOU"))
	_player_grid = _grid(left)

	var center := _column(row, tr("TRADE_DEAL"))
	center.custom_minimum_size = Vector2(300, 0)
	center.add_child(UiKit.label(tr("TRADE_GIVE"), UiKit.MUTED, 15))
	_give_list = VBoxContainer.new()
	_give_list.add_theme_constant_override("separation", 4)
	center.add_child(_give_list)
	center.add_child(UiKit.label(tr("TRADE_TAKE"), UiKit.MUTED, 15))
	_take_list = VBoxContainer.new()
	_take_list.add_theme_constant_override("separation", 4)
	center.add_child(_take_list)
	_balance = UiKit.label("", UiKit.ACCENT, 20)
	_balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	center.add_child(_balance)

	_weight = UiKit.label("", UiKit.MUTED, 16)
	_weight.autowrap_mode = TextServer.AUTOWRAP_OFF
	center.add_child(_weight)

	_reason = UiKit.label("", UiKit.DEBUFF, 16, true)
	_reason.custom_minimum_size = Vector2(280, 0)
	center.add_child(_reason)

	var right := _column(row, tr("TRADE_THEM"))
	_merchant_grid = _grid(right)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(bottom)

	var leave := UiKit.button(tr("TRADE_LEAVE"))
	leave.custom_minimum_size = Vector2(160, 46)
	leave.pressed.connect(_on_leave)
	bottom.add_child(leave)

	_accept = UiKit.button(tr("TRADE_ACCEPT"))
	_accept.custom_minimum_size = Vector2(200, 46)
	_accept.pressed.connect(_on_accept)
	bottom.add_child(_accept)

	EventBus.inventory_changed.connect(_refresh)
	_refresh()

func _column(parent: Node, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	box.add_child(UiKit.label(title, UiKit.MUTED, 15))
	return box

func _grid(parent: Node) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	return grid

func _refresh() -> void:
	if _session == null:
		return
	_fill_player()
	_fill_merchant()
	_fill_offers()

	var reason: String = _session.check()
	if reason == "MSG_TRADE_EMPTY":
		_balance.text = tr("TRADE_EVEN")
	else:
		var b: int = _session.balance()
		if b > 0:
			_balance.text = "%s: %d" % [tr("TRADE_PAY"), b]
		elif b < 0:
			_balance.text = "%s: %d" % [tr("TRADE_RECEIVE"), -b]
		else:
			_balance.text = tr("TRADE_EVEN")
	_balance.add_theme_color_override("font_color", UiKit.DEBUFF if reason == "MSG_TRADE_MONEY" else UiKit.ACCENT)
	var max_weight := int(DataLoader.map_weights.get("balance", {}).get("max_weight", 0))
	var after := _session.weight_after()
	_weight.text = "%s: %d / %d" % [tr("TRADE_WEIGHT"), after, max_weight]
	_weight.add_theme_color_override("font_color",
		UiKit.DEBUFF if max_weight > 0 and after > max_weight else UiKit.MUTED)
	_reason.text = "" if reason == "" else tr(reason)
	_accept.disabled = reason != ""
	_accept.tooltip_text = "" if reason == "" else tr(reason)

func _fill_player() -> void:
	for child in _player_grid.get_children():
		child.queue_free()
	if Game.state.inventory.is_empty():
		_player_grid.add_child(UiKit.label(tr("TRADE_NO_GOODS"), UiKit.MUTED, 15))
		return
	for slot in Game.state.inventory:
		var gid := str(slot.get("goodId", ""))
		var good: GoodDef = DataLoader.goods.get(gid)
		if good == null:
			continue
		var left: int = Game.state.inventory_count(gid) - _session.give_qty(gid)
		var price: int = EconomySystem.sell_price(good, _city, Game.state)
		_player_grid.add_child(_cell(gid, DataLoader.loc(good.name_key, good.name), left, price, "give"))

func _fill_merchant() -> void:
	for child in _merchant_grid.get_children():
		child.queue_free()
	var ids: Array = _session.stock.keys()
	ids.sort()
	if ids.is_empty():
		_merchant_grid.add_child(UiKit.label(tr("TRADE_NO_STOCK"), UiKit.MUTED, 15))
		return
	for gid in ids:
		var good: GoodDef = DataLoader.goods.get(gid)
		if good == null:
			continue
		var left: int = _session.stock_qty(gid) - _session.take_qty(gid)
		var price: int = EconomySystem.buy_price(good, _city, Game.state)
		_merchant_grid.add_child(_cell(gid, DataLoader.loc(good.name_key, good.name), left, price, "take"))

func _cell(gid: String, good_name: String, left: int, price: int, mode: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 52)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)

	row.add_child(UiKit.good_icon(gid, 34))

	var text := UiKit.label("%s ×%d — %d" % [good_name, left, price], UiKit.TEXT, 17)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)

	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = left <= 0
	button.pressed.connect(_on_cell_press.bind(gid, mode))
	button.gui_input.connect(_on_cell_input.bind(gid, mode))
	panel.add_child(button)

	if left <= 0:
		panel.modulate = Color(1, 1, 1, 0.5)
	return panel

func _on_cell_press(gid: String, mode: String) -> void:
	if mode == "give":
		_session.add_give(gid)
	else:
		_session.add_take(gid)
	TradeSystem.remember(_session)
	_refresh()

func _on_cell_input(event: InputEvent, gid: String, mode: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if mode == "give":
			_session.remove_give(gid)
		else:
			_session.remove_take(gid)
		TradeSystem.remember(_session)
		_refresh()

func _fill_offers() -> void:
	for child in _give_list.get_children():
		child.queue_free()
	for child in _take_list.get_children():
		child.queue_free()
	for gid in _session.give.keys():
		var good: GoodDef = DataLoader.goods.get(gid)
		if good != null:
			var l := UiKit.label("%s ×%d" % [DataLoader.loc(good.name_key, good.name), _session.give_qty(gid)], UiKit.DEBUFF, 16)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			_give_list.add_child(l)
	for gid in _session.take.keys():
		var good: GoodDef = DataLoader.goods.get(gid)
		if good != null:
			var l := UiKit.label("%s ×%d" % [DataLoader.loc(good.name_key, good.name), _session.take_qty(gid)], UiKit.BUFF, 16)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			_take_list.add_child(l)

func _on_accept() -> void:
	if _session.accept():
		TradeSystem.remember(_session)
		UiKit.toast(self, tr("TRADE_OK"))
	_refresh()

func _on_leave() -> void:
	TradeSystem.remember(_session)
	Router.pop()
