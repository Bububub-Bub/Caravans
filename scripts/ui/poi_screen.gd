extends Control

const PoiDef := preload("res://scripts/data/poi_def.gd")
const ChoiceDef := preload("res://scripts/data/choice_def.gd")

var _poi: PoiDef
var _result_box: VBoxContainer
var _continue: Button
var _choice_buttons: Array[Button] = []

func setup(params: Dictionary) -> void:
	_poi = DataLoader.pois.get(str(params.get("poi_id", "")))
	var box := UiKit.screen(self)
	if _poi == null:
		return

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(head)
	head.add_child(UiKit.node_icon(_poi.subtype, "poi", 72))
	var title := UiKit.title(DataLoader.loc(_poi.title_key, _poi.title), 36)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)

	box.add_child(UiKit.label(DataLoader.loc(_poi.text_key, _poi.text), UiKit.TEXT, 20, true))

	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	box.add_child(choices)
	for choice in _poi.choices:
		var button := UiKit.button(DataLoader.loc(choice.label_key, choice.label))
		button.custom_minimum_size = Vector2(0, 44)
		button.disabled = not ConditionParser.evaluate(choice.condition, Game.state)
		button.pressed.connect(_on_choice.bind(choice))
		choices.add_child(button)
		_choice_buttons.append(button)

	_result_box = VBoxContainer.new()
	_result_box.add_theme_constant_override("separation", 8)
	box.add_child(_result_box)

	_continue = UiKit.button(tr("POI_CONTINUE"))
	_continue.custom_minimum_size = Vector2(0, 44)
	_continue.disabled = true
	_continue.pressed.connect(_on_continue)
	box.add_child(_continue)

	if not Game.state.tutorial_seen_poi:
		Game.state.tutorial_seen_poi = true
		_show_tutorial(tr("TUTORIAL_POI"))

func _on_choice(choice: ChoiceDef) -> void:
	for button in _choice_buttons:
		button.disabled = true

	var result := EffectExecutor.execute(choice.effects, Game.state)
	var texts: Array = []
	if choice.result_text != "":
		texts.append(DataLoader.loc(choice.result_text_key, choice.result_text))
	texts.append_array(result["result_texts"])

	var panel := PanelContainer.new()
	_result_box.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)
	inner.add_child(UiKit.label(tr("POI_RESULT"), UiKit.ACCENT, 16))
	if texts.is_empty():
		inner.add_child(UiKit.label("—", UiKit.MUTED, 18))
	for t in texts:
		inner.add_child(UiKit.label(str(t), UiKit.TEXT, 18))
	for refusal in result["refusals"]:
		inner.add_child(UiKit.label(tr(str(refusal)), UiKit.DEBUFF, 16))
	_continue.disabled = false

func _show_tutorial(text: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.dialog_text = text
	dialog.ok_button_text = tr("TUTORIAL_OK")
	add_child(dialog)
	dialog.popup_centered()
	dialog.confirmed.connect(dialog.queue_free)

func _on_continue() -> void:
	Router.pop()
	Game.leave_node()
