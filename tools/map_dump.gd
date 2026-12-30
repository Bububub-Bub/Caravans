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
	print(JSON.stringify(graph.to_dict()))
	quit(0)
