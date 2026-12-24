extends Node

func _ready() -> void:
	var errors := DataValidator.validate_all({
		"goods": DataLoader.goods, "cities": DataLoader.cities, "pois": DataLoader.pois,
		"statuses": DataLoader.statuses, "lore": DataLoader.lore, "schemas": DataLoader.schemas, "map_weights": DataLoader.map_weights
	})
	for e in errors:
		print("DATA: %s" % e)
	print("Ошибок данных: %d" % errors.size())
	get_tree().quit(0 if errors.is_empty() else 1)
