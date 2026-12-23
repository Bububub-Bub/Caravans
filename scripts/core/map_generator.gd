extends Node

const MapGraph := preload("res://scripts/core/map_graph.gd")
const MapNode := preload("res://scripts/core/map_node.gd")

func generate(seed_value: int, config: Dictionary) -> MapGraph:
	var attempts := int(config.get("map", {}).get("max_attempts", 60))
	var first_errors: Array[String] = []
	for i in attempts:
		var graph := _build(seed_value + i, config)
		if graph.nodes_by_id.size() != graph.all_nodes().size():
			push_error("MapGenerator: орфан! nodes_by_id=%d, in layers=%d"
				% [graph.nodes_by_id.size(), graph.all_nodes().size()])
		if graph == null:
			continue
		var errors := graph.validate(config)
		if errors.is_empty():
			return graph
		if first_errors.is_empty():
			first_errors = errors
	push_error("MapGenerator: карта не собрана (seed %d), первые нарушения: %s" % [seed_value, ", ".join(first_errors)])
	return null

func _build(seed_value: int, config: Dictionary) -> MapGraph:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var map_cfg: Dictionary = config.get("map", {})
	var layer_count := int(map_cfg.get("layers", 12))
	var min_n := int(map_cfg.get("min_nodes", 3))
	var max_n := int(map_cfg.get("max_nodes", 5))

	var graph := MapGraph.new()
	graph.seed = seed_value

	for layer_idx in layer_count:
		var count := maxi(1, rng.randi_range(min_n, max_n))
		if layer_idx == 0:
			count = maxi(1, rng.randi_range(1, 2))
		elif layer_idx == layer_count - 1:
			count = 1
		var nodes: Array = []
		for i in count:
			var node := MapNode.new()
			node.id = "node_%d_%d" % [layer_idx, i]
			node.layer = layer_idx
			node.index_in_layer = i
			nodes.append(node)
			graph.nodes_by_id[node.id] = node
		graph.layers.append(nodes)
		if layer_idx > 0:
			_connect(graph.layers[layer_idx - 1], nodes, rng, map_cfg)

	print("SEED ", seed_value, " after build: layer0=", graph.layers[0].size(), " total=", graph.all_nodes().size())
	_assign_types(graph, rng, config)
	print("SEED ", seed_value, " after types: layer0=", graph.layers[0].size())
	_repair(graph, config)
	print("SEED ", seed_value, " after repair: layer0=", graph.layers[0].size())
	_assign_refs(graph, rng)
	print("SEED ", seed_value, " after refs: layer0=", graph.layers[0].size())
	return graph

func _connect(from_nodes: Array, to_nodes: Array, rng: RandomNumberGenerator, cfg: Dictionary) -> void:
	var min_e := int(cfg.get("min_edges", 1))
	var max_e := int(cfg.get("max_edges", 3))
	var n := from_nodes.size()
	var dst := to_nodes.size()
	for i in n:
		# отрезок целей для источника i: [b, limit], отрезки монотонны и не пересекаются
		var b := (i * dst) / n
		var e := ((i + 1) * dst) / n - 1
		var limit := dst - 1
		if i + 1 < n:
			limit = ((i + 1) * dst) / n
		var hi := maxi(e, b)
		hi = mini(hi + rng.randi_range(0, maxi(0, max_e - 1)), limit)
		hi = maxi(hi, mini(b + min_e - 1, limit))
		var src: MapNode = from_nodes[i]
		for t in range(b, hi + 1):
			src.next_ids.append(to_nodes[t].id)

func _assign_types(graph: MapGraph, rng: RandomNumberGenerator, config: Dictionary) -> void:
	var last := graph.layers.size() - 1
	for node in graph.all_nodes():
		node.node_type = "poi"
	graph.layers[last][0].node_type = "city"

	var prev_city := -10
	for layer_idx in range(2, last - 1):
		if layer_idx - prev_city < 2:
			continue
		if rng.randf() < 0.28:
			_mark_layer(graph, layer_idx, "city")
			prev_city = layer_idx

	var chosen := _count_city_layers(graph, last)
	var needed := int(config.get("map", {}).get("min_cities_per_path", 2)) - 1
	var candidates: Array = []
	for layer_idx in range(2, last - 1):
		if graph.layers[layer_idx][0].node_type != "city":
			candidates.append(layer_idx)
	while chosen < needed and not candidates.is_empty():
		var pick := rng.randi_range(0, candidates.size() - 1)
		var layer_idx: int = candidates[pick]
		candidates.remove_at(pick)
		if _layer_touches_city(graph, layer_idx, last):
			continue
		_mark_layer(graph, layer_idx, "city")
		chosen += 1

func _mark_layer(graph: MapGraph, layer_idx: int, node_type: String) -> void:
	for node in graph.layers[layer_idx]:
		node.node_type = node_type

func _layer_touches_city(graph: MapGraph, layer_idx: int, last: int) -> bool:
	for off in [-1, 1]:
		var nl: int = layer_idx + off
		if nl < 0 or nl > last:
			continue
		if graph.layers[nl][0].node_type == "city":
			return true
	return false

func _count_city_layers(graph: MapGraph, last: int) -> int:
	var count := 0
	for i in range(1, last):
		if graph.layers[i][0].node_type == "city":
			count += 1
	return count

func _repair(graph: MapGraph, config: Dictionary) -> void:
	var last := graph.layers.size() - 1
	var map_cfg: Dictionary = config.get("map", {})
	var min_cities := int(map_cfg.get("min_cities_per_path", 2))
	var min_poi := int(map_cfg.get("min_poi_per_path", 4))
	for _pass in 40:
		var changed := false
		for node in graph.all_nodes():
			if node.node_type == "city" and node.layer < last:
				var parents := graph.get_parents(node.id)
				if parents.is_empty():
					continue
				var all_city := true
				for p in parents:
					if p.node_type != "city":
						all_city = false
						break
				if all_city:
					node.node_type = "poi"
					changed = true
		if graph.min_on_paths("city") < min_cities:
			changed = _convert(graph, "poi", "city", last) or changed
		if graph.min_on_paths("poi") < min_poi:
			changed = _convert(graph, "city", "poi", last) or changed
		if not changed:
			return

func _convert(graph: MapGraph, from_type: String, to_type: String, last: int) -> bool:
	for node in graph.all_nodes():
		if node.node_type != from_type or node.layer >= last:
			continue
		if to_type == "city":
			var bad := false
			for p in graph.get_parents(node.id):
				if p.node_type == "city":
					bad = true
					break
			if bad:
				continue
			for c in graph.get_next_nodes(node.id):
				if c.node_type == "city":
					bad = true
					break
			if bad:
				continue
		node.node_type = to_type
		return true
	return false

func _assign_refs(graph: MapGraph, rng: RandomNumberGenerator) -> void:
	var subtype_weights: Dictionary = DataLoader.map_weights.get("poi_subtype_weights", {})
	var city_ids: Array = DataLoader.cities.keys()
	var poi_by_subtype: Dictionary = {}
	for poi in DataLoader.pois.values():
		if not poi_by_subtype.has(poi.subtype):
			poi_by_subtype[poi.subtype] = []
		poi_by_subtype[poi.subtype].append(poi.id)
	var subtypes: Array = poi_by_subtype.keys()
	if not subtypes.is_empty():
		subtypes.sort()

	for node in graph.all_nodes():
		if node.node_type == "city":
			node.ref_id = "" if city_ids.is_empty() else str(city_ids[rng.randi_range(0, city_ids.size() - 1)])
			node.subtype = ""
			continue
		var subtype := _weighted_key(subtype_weights, subtypes, rng)
		node.subtype = subtype
		var pool: Array = poi_by_subtype.get(subtype, [])
		node.ref_id = str(pool[rng.randi_range(0, pool.size() - 1)]) if not pool.is_empty() else ""

func _weighted_key(weights: Dictionary, fallback: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in weights.keys():
		total += int(weights[k])
	if total <= 0:
		return str(fallback[0]) if not fallback.is_empty() else ""
	var roll := rng.randi_range(1, total)
	var acc := 0
	for k in weights.keys():
		acc += int(weights[k])
		if roll <= acc:
			return str(k)
	return str(fallback[0]) if not fallback.is_empty() else ""
