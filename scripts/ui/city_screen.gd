extends Control

const CityDef := preload("res://scripts/data/city_def.gd")
const GoodDef := preload("res://scripts/data/good_def.gd")

var _city: CityDef
var _tabs: TabContainer
var _market_list: VBoxContainer
var _rest_button: Button
var _rest_hint: Label
var _reputation_box: VBoxContainer

func setup(params: Dictionary) -> void:
	_city = DataLoader.cities.get(str(params.get("city_id", "")))
	var box := UiKit.screen(self)
	if _city == null:
		box.add_child(UiKit.title("?"))
		return
	if Game.state != null:
		TradeSystem.ensure_stock_exists(Game.state, _city)
	box.add_child(UiKit.title(DataLoader.loc(_city.name_key, _city.name), 44))
	box.add_child(UiKit.label("%s: %s" % [tr("CITY_FACTION"), DataLoader.faction_name(_city.faction)], UiKit.MUTED, 16))

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(900, 520)
	box.add_child(_tabs)
	_build_market()
	_build_rumors()
	_build_reputation()
	_build_rest()

	var leave := UiKit.button(tr("CITY_LEAVE"))
	leave.pressed.connect(_on_leave)
	box.add_child(leave)

	EventBus.inventory_changed.connect(_refresh_market)
	EventBus.money_changed.connect(_on_money)

	if Game.mark_tutorial("city"):
		_show_tutorial(tr("TUTORIAL_CITY"))

func _on_money(_value: int) -> void:
	_refresh_market()

func _add_tab(content: Control, title_key: String) -> void:
	_tabs.add_child(content)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, tr(title_key))

func _build_market() -> void:
	var box := VBoxContainer.new()
	box.name = "MarketTab"
	_add_tab(box, "CITY_MARKET")

	var trade := UiKit.button(tr("CITY_TRADE"))
	trade.custom_minimum_size = Vector2(0, 48)
	trade.pressed.connect(_on_trade)
	box.add_child(trade)

	_market_list = VBoxContainer.new()
	_market_list.add_theme_constant_override("separation", 6)
	box.add_child(_market_list)
	_refresh_market()

func _on_trade() -> void:
	Router.push("TradeScreen", {"city_id": _city.id})

func _refresh_market() -> void:
	if Game.state == null or _market_list == null:
		return
	var stock: Dictionary = Game.state.merchant_stock.get(_city.id, {})

	for child in _market_list.get_children():
		child.queue_free()

	var stocked: Array = []
	var missing: Array = []
	for gid in DataLoader.goods.keys():
		if int(stock.get(gid, 0)) > 0:
			stocked.append(gid)
		else:
			missing.append(gid)
	stocked.sort()
	missing.sort()

	for gid in stocked:
		_market_list.add_child(_market_row(gid, int(stock.get(gid, 0))))
	for gid in missing:
		_market_list.add_child(_market_row(gid, 0))

func _market_row(gid: String, qty: int) -> PanelContainer:
	var good: GoodDef = DataLoader.goods[gid]
	var panel := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	row.add_child(UiKit.good_icon(gid))
	row.add_child(UiKit.label(DataLoader.loc(good.name_key, good.name), UiKit.TEXT, 18))

	var info := UiKit.label("", UiKit.MUTED, 16)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(info)

	if qty > 0:
		info.text = "%s %d / %s %d · %s %d" % [
			tr("CITY_PRICE_BUY"), EconomySystem.buy_price(good, _city, Game.state),
			tr("CITY_PRICE_SELL"), EconomySystem.sell_price(good, _city, Game.state),
			tr("CITY_STOCK"), qty]
	else:
		info.text = tr("CITY_NO_STOCK")
		panel.modulate = Color(1, 1, 1, 0.45)
	return panel

func _build_rumors() -> void:
	var box := VBoxContainer.new()
	box.name = "RumorsTab"
	_add_tab(box, "CITY_RUMORS")
	for i in _city.rumors.size():
		var key := "%s:%d" % [_city.id, i]
		var panel := PanelContainer.new()
		box.add_child(panel)
		var row := HBoxContainer.new()
		panel.add_child(row)
		var text := UiKit.label("", UiKit.TEXT, 18, true)
		text.custom_minimum_size = Vector2(520, 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var rumor_cost := int(DataLoader.map_weights.get("balance", {}).get("rumor_cost", 5))
		var button := UiKit.button(tr("CITY_RUMOR_COST") % rumor_cost)
		row.add_child(button)
		if Game.state.rumors_bought.has(key):
			text.text = DataLoader.loc(_city.rumor_keys[i], _city.rumors[i])
			button.disabled = true
			button.text = tr("CITY_RUMOR_BOUGHT")
		else:
			text.text = "•••"
			button.pressed.connect(_buy_rumor.bind(key, i, text, button))

func _buy_rumor(_key: String, index: int, text: Label, button: Button) -> void:
	var error := Game.buy_rumor(_city.id, index)
	if error != "":
		UiKit.toast(self, tr(error))
		return
	text.text = DataLoader.loc(_city.rumor_keys[index], _city.rumors[index])
	button.disabled = true
	button.text = tr("CITY_RUMOR_BOUGHT")

func _build_reputation() -> void:
	_reputation_box = VBoxContainer.new()
	_reputation_box.name = "RepTab"
	_add_tab(_reputation_box, "CITY_REP")
	_refresh_reputation()

func _build_rest() -> void:
	var box := VBoxContainer.new()
	box.name = "RestTab"
	_add_tab(box, "CITY_REST")
	var cost := int(DataLoader.map_weights.get("balance", {}).get("rest_cost", 15))
	_rest_button = UiKit.button(tr("CITY_REST_COST") % cost)
	box.add_child(_rest_button)
	_rest_hint = UiKit.label("", UiKit.MUTED, 16)
	box.add_child(_rest_hint)
	_rest_button.pressed.connect(_rest)
	_refresh_rest()

func _refresh_rest() -> void:
	if _rest_button == null or Game.state == null:
		return
	_rest_button.disabled = not Game.can_rest(_city.id)
	if Game.state.rested:
		_rest_hint.text = tr("CITY_REST_DONE")
	elif StatusSystem.debuffs(Game.state).is_empty():
		_rest_hint.text = tr("CITY_REST_NONE")
	elif not Game.can_rest(_city.id):
		_rest_hint.text = tr("MSG_NO_MONEY")
	else:
		_rest_hint.text = ""

func _rest() -> void:
	if Game.rest(_city.id):
		UiKit.toast(self, tr("CITY_REST_DONE"))
	_refresh_rest()

func on_shown() -> void:
	_refresh_market()
	_refresh_rest()
	_refresh_reputation()

func _show_tutorial(text: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.exclusive = false
	dialog.dialog_text = text
	dialog.ok_button_text = tr("TUTORIAL_OK")
	add_child(dialog)
	dialog.popup_centered()
	dialog.confirmed.connect(dialog.queue_free)

func _on_leave() -> void:
	Router.pop()
	Game.leave_node()

func _refresh_reputation() -> void:
	if _reputation_box == null or Game.state == null:
		return
	for child in _reputation_box.get_children():
		_reputation_box.remove_child(child)
		child.queue_free()
	var level := int(Game.state.reputation.get(_city.faction, 0))
	_reputation_box.add_child(UiKit.label(tr("REP_%d" % level), UiKit.ACCENT, 28))
	_reputation_box.add_child(UiKit.label(tr("CITY_REP_EFFECT"), UiKit.TEXT, 18))
	_reputation_box.add_child(UiKit.label("%s: ×%.2f" % [tr("CITY_PRICE_BUY"), clampf(1.0 - 0.02 * level, 0.7, 1.3)], UiKit.MUTED, 16))
	_reputation_box.add_child(UiKit.label("%s: ×%.2f" % [tr("CITY_PRICE_SELL"), clampf(1.0 + 0.02 * level, 0.7, 1.3)], UiKit.MUTED, 16))
	_reputation_box.add_child(UiKit.label("%s: %s" % [tr("CITY_FACTION"), DataLoader.faction_name(_city.faction)], UiKit.MUTED, 16))
