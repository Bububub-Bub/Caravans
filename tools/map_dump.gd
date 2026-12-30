extends SceneTree

func _init() -> void:
	await process_frame
	var loader = root.get_node_or_null("/root/DataLoader")
	var gen = root.get_node_or_null("/root/MapGenerator")
	if loader == null or gen == null:
		push_error("нет автозагрузок")
		quit(1)
		return
	var seed_value: int = 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = int(arg.trim_prefix("--seed="))
	if seed_value == 0:
		push_error("нужен --seed=")
		quit(1)
		return
	var graph = gen.generate(seed_value, loader.map_weights)
	if graph == null:
		quit(1)
		return
	print("#layers=%d" % graph.layers.size())
	print("#nodes=%d" % graph.all_nodes().size())
	var errors: Array[String] = graph.validate(loader.map_weights)
	print("#errors=%d" % errors.size())
	for e in errors:
		print("#err %s" % e)
	var city_layers: Array = []
	for node in graph.all_nodes():
		if node.node_type == "city":
			city_layers.append(int(node.layer))
	var min_gap := 999
	for i in city_layers.size():
		for j in range(i + 1, city_layers.size()):
			min_gap = mini(min_gap, absi(int(city_layers[i]) - int(city_layers[j])))
	print("#cities=%d #min_city_layer_gap=%d" % [city_layers.size(), min_gap])
	print(JSON.stringify(graph.to_dict()))
	quit(0)
