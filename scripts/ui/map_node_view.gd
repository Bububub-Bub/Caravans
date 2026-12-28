extends Control

signal node_clicked(node_id: String)

const CityDef := preload("res://scripts/data/city_def.gd")
const PoiDef := preload("res://scripts/data/poi_def.gd")
const MapNode := preload("res://scripts/core/map_node.gd")

const SIZE := Vector2(72, 72)

var node_id: String = ""
var node_type: String = "poi"
var subtype: String = ""

var _state: String = "locked"
var _button: Button
var _icon: TextureRect

func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = " "

	_icon = UiKit.node_icon(subtype, node_type, 64)
	_icon.position = Vector2(4, 4)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_button = Button.new()
	_button.flat = true
	_button.position = Vector2.ZERO
	_button.size = SIZE
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(_on_pressed)
	add_child(_button)

	set_state(_state)

func set_state(state: String) -> void:
	_state = state
	match state:
		"locked":
			modulate = Color(0.5, 0.5, 0.55, 0.8)
			_button.disabled = true
		"available":
			modulate = Color(1, 1, 1, 1)
			_button.disabled = false
		"visited":
			modulate = Color(0.7, 1, 0.75, 0.95)
			_button.disabled = true
		"current":
			modulate = Color(1, 0.96, 0.65, 1)
			_button.disabled = true
	queue_redraw()

func _draw() -> void:
	var color: Color = UiKit.MUTED
	var width := 2.0
	match _state:
		"available":
			color = UiKit.ACCENT
			width = 3.0
		"current":
			color = Color(1, 0.96, 0.65)
			width = 4.0
		"visited":
			color = UiKit.BUFF
	draw_rect(Rect2(Vector2.ZERO, size), color, false, width)

func _on_pressed() -> void:
	if _state == "available":
		node_clicked.emit(node_id)

func _make_custom_tooltip(_for_text: String) -> Object:
	var panel := PanelContainer.new()
	panel.add_child(UiKit.label(_tooltip_text(), UiKit.TEXT, 16))
	return panel

func _tooltip_text() -> String:
	if Game.graph == null:
		return ""
	var node: MapNode = Game.graph.get_node_by_id(node_id)
	if node == null:
		return ""
	if node_type == "city":
		var city: CityDef = DataLoader.cities.get(node.ref_id)
		return "%s — %s" % [tr("NODE_CITY"), DataLoader.loc(city.name_key, city.name) if city != null else "?"]
	var poi: PoiDef = DataLoader.pois.get(node.ref_id)
	return "%s — %s" % [tr("NODE_%s" % subtype), DataLoader.loc(poi.title_key, poi.title) if poi != null else "?"]
