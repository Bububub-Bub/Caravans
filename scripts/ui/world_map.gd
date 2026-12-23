extends Control

const MapNode := preload("res://scripts/core/map_node.gd")
const NODE_SCENE := preload("res://scenes/map/MapNodeView.tscn")
const EDGE_SCENE := preload("res://scenes/map/MapEdgeView.tscn")
const MARGIN := 90.0

var _nodes_layer: Control
var _edges_layer: Control
var _views: Dictionary = {}

func setup(_params: Dictionary = {}) -> void:
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_edges_layer = Control.new()
	_edges_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edges_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edges_layer)

	_nodes_layer = Control.new()
	_nodes_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nodes_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_nodes_layer)

	resized.connect(_layout)
	await get_tree().process_frame
	_rebuild()
	_layout()

func on_shown() -> void:
	_refresh_states()

func _rebuild() -> void:
	for child in _nodes_layer.get_children():
		child.queue_free()
	for child in _edges_layer.get_children():
		child.queue_free()
	_views.clear()
	if Game.graph == null:
		return
	for node in Game.graph.all_nodes():
		var view := NODE_SCENE.instantiate()
		view.node_id = node.id
		view.node_type = node.node_type
		view.subtype = node.subtype
		_views[node.id] = view
		view.node_clicked.connect(_on_node_clicked)
		_nodes_layer.add_child(view)
	_refresh_states()

func _layout() -> void:
	if Game.graph == null or _views.is_empty():
		return
	var layer_count := Game.graph.layers.size()
	var step_x := (size.x - MARGIN * 2.0) / maxf(1.0, float(layer_count - 1))
	for layer_idx in layer_count:
		var layer: Array = Game.graph.layers[layer_idx]
		var step_y := (size.y - MARGIN * 2.0) / maxf(1.0, float(layer.size() + 1))
		for i in layer.size():
			var node: MapNode = layer[i]
			var view: Control = _views.get(node.id)
			if view == null:
				continue
			view.position = Vector2(MARGIN + step_x * layer_idx, MARGIN + step_y * (i + 1))
	_draw_edges()

func _draw_edges() -> void:
	for child in _edges_layer.get_children():
		child.queue_free()
	if Game.graph == null:
		return
	var available := _available_ids()
	for node in Game.graph.all_nodes():
		for nid in node.next_ids:
			var a: Control = _views.get(node.id)
			var b: Control = _views.get(nid)
			if a == null or b == null:
				continue
			var line: Line2D = EDGE_SCENE.instantiate()
			line.points = PackedVector2Array([a.position + a.size * 0.5, b.position + b.size * 0.5])
			line.default_color = _edge_color(node, nid, available)
			_edges_layer.add_child(line)

func _edge_color(from: MapNode, to_id: String, available: Array[String]) -> Color:
	if from.visited:
		return UiKit.BUFF
	if available.has(to_id):
		return UiKit.ACCENT
	return UiKit.MUTED

func _available_ids() -> Array[String]:
	var ids: Array[String] = []
	if Game.state == null or Game.graph == null:
		return ids
	for n in Game.graph.get_available_nodes(Game.state.current_node_id):
		ids.append(n.id)
	return ids

func _refresh_states() -> void:
	if Game.state == null or Game.graph == null:
		return
	var available := _available_ids()
	var current := Game.state.current_node_id
	for node in Game.graph.all_nodes():
		var view: Control = _views.get(node.id)
		if view == null:
			continue
		if node.id == current:
			view.set_state("current")
		elif available.has(node.id):
			view.set_state("available")
		elif node.visited:
			view.set_state("visited")
		else:
			view.set_state("locked")
	_draw_edges()

func _on_node_clicked(node_id: String) -> void:
	if Game.state == null:
		return
	Game.move_to(node_id)
