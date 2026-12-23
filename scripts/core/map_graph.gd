extends RefCounted

const MapNode := preload("res://scripts/core/map_node.gd")

var seed: int = 0
var layers: Array = []
var nodes_by_id: Dictionary = {}

func get_node_by_id(node_id: String) -> MapNode:
	return nodes_by_id.get(node_id)

func get_start_nodes() -> Array:
	for layer in layers:
		if not (layer as Array).is_empty():
			return (layer as Array).duplicate()
	return []

func get_next_nodes(node_id: String) -> Array:
	var result: Array = []
	var node := get_node_by_id(node_id)
	if node == null:
		return result
	for nid in node.next_ids:
		var n := get_node_by_id(nid)
		if n != null:
			result.append(n)
	return result

func get_parents(node_id: String) -> Array:
	var result: Array = []
	var node := get_node_by_id(node_id)
	if node == null or node.layer <= 0 or node.layer >= layers.size():
		return result
	for n in layers[node.layer - 1]:
		if n.next_ids.has(node_id):
			result.append(n)
	return result

func get_final_node() -> MapNode:
	if layers.is_empty():
		return null
	var last: Array = layers[layers.size() - 1]
	return last[0] if not last.is_empty() else null

func get_available_nodes(current_node_id: String) -> Array:
	if current_node_id == "":
		return get_start_nodes()
	return get_next_nodes(current_node_id)

func mark_visited(node_id: String) -> void:
	var node := get_node_by_id(node_id)
	if node != null:
		node.visited = true

func all_nodes() -> Array:
	var out: Array = []
	for layer in layers:
		for n in layer:
			out.append(n)
	return out

func to_dict() -> Dictionary:
	var flat: Array = []
	for n in all_nodes():
		var nd: Dictionary = n.to_dict()
		nd["next"] = (nd["next"] as Array).duplicate()
		flat.append(nd)
	return {"seed": seed, "nodes": flat}

func apply_dict(d: Dictionary) -> void:
	seed = int(d.get("seed", 0))
	layers = []
	nodes_by_id = {}
	var max_layer := -1
	for raw in d.get("nodes", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var node = MapNode.new()
		node.apply_dict(raw)
		if node.id == "":
			push_warning("apply_dict: узел без id")
			continue
		if nodes_by_id.has(node.id):
			push_warning("apply_dict: дубликат id %s" % node.id)
		nodes_by_id[node.id] = node
		max_layer = maxi(max_layer, node.layer)
	if max_layer < 0:
		return
	for i in max_layer + 1:
		layers.append([])
	for node in nodes_by_id.values():
		while layers.size() <= node.layer:
			layers.append([])
		layers[node.layer].append(node)
	for layer in layers:
		layer.sort_custom(func(a, b): return a.index_in_layer < b.index_in_layer)

func validate(config: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if layers.size() < 2:
		errors.append("слишком мало слоёв")
		return errors
	for i in layers.size():
		if (layers[i] as Array).is_empty():
			errors.append("пустой слой %d" % i)
	if not errors.is_empty():
		return errors
	var final := get_final_node()
	if final == null or final.node_type != "city":
		errors.append("финальный узел не город")
	_check_reachable(errors)
	_check_paths_end(errors)
	_check_crossings(errors)
	_check_consecutive_cities(errors)
	var map_cfg: Dictionary = config.get("map", {})
	var min_cities := int(map_cfg.get("min_cities_per_path", 2))
	var min_poi := int(map_cfg.get("min_poi_per_path", 4))
	if min_on_paths("city") < min_cities:
		errors.append("на некоторых путях меньше %d городов" % min_cities)
	if min_on_paths("poi") < min_poi:
		errors.append("на некоторых путях меньше %d POI" % min_poi)
	return errors

func _check_reachable(errors: Array[String]) -> void:
	var seen: Dictionary = {}
	var queue: Array = get_start_nodes().duplicate()
	for n in queue:
		seen[n.id] = true
	while not queue.is_empty():
		var cur = queue.pop_back()
		for nxt in get_next_nodes(cur.id):
			if not seen.has(nxt.id):
				seen[nxt.id] = true
				queue.append(nxt)
	if seen.size() != nodes_by_id.size():
		errors.append("есть недостижимые узлы")

func _check_paths_end(errors: Array[String]) -> void:
	for node in all_nodes():
		if node.layer < layers.size() - 1 and node.next_ids.is_empty():
			errors.append("тупик в узле %s" % node.id)

func _check_crossings(errors: Array[String]) -> void:
	for i in layers.size() - 1:
		var edges: Array = []
		for node in layers[i]:
			for nid in node.next_ids:
				var t := get_node_by_id(nid)
				if t != null:
					edges.append([node.index_in_layer, t.index_in_layer])
		for a in edges.size():
			for b in range(a + 1, edges.size()):
				var e1: Array = edges[a]
				var e2: Array = edges[b]
				if e1[0] < e2[0] and e1[1] > e2[1]:
					errors.append("пересечение рёбер в слое %d" % i)

func _check_consecutive_cities(errors: Array[String]) -> void:
	for node in all_nodes():
		if node.node_type != "city":
			continue
		var parents := get_parents(node.id)
		if parents.is_empty():
			continue
		var all_city := true
		for p in parents:
			if p.node_type != "city":
				all_city = false
				break
		if all_city:
			errors.append("два города подряд перед %s" % node.id)

func min_on_paths(node_type: String) -> int:
	var INF := 1 << 20
	var best: Dictionary = {}
	for layer in layers:
		for node in layer:
			var own := 1 if node.node_type == node_type else 0
			if node.layer == 0:
				best[node.id] = own
				continue
			var min_parent := INF
			for p in get_parents(node.id):
				min_parent = mini(min_parent, int(best.get(p.id, INF)))
			best[node.id] = own + (0 if min_parent == INF else min_parent)
	var final := get_final_node()
	if final == null:
		return 0
	return int(best.get(final.id, 0))
