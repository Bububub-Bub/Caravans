extends Node

const MapNode := preload("res://scripts/core/map_node.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const CityDef := preload("res://scripts/data/city_def.gd")
const PoiDef := preload("res://scripts/data/poi_def.gd")

func resolve(node: MapNode, state: GameState) -> Dictionary:
	var result := {"node_type": node.node_type, "ref_id": node.ref_id, "result_text": ""}
	match node.node_type:
		"city":
			result["result_text"] = _resolve_city(node, state)
		"poi":
			result["result_text"] = _resolve_poi(node, state)
	return result

func _resolve_city(node: MapNode, state: GameState) -> String:
	var city: CityDef = DataLoader.cities.get(node.ref_id)
	if city == null:
		return ""
	EventBus.city_entered.emit(city.id)
	for lid in city.lore_fragment_ids:
		LoreSystem.unlock(state, lid)
	TradeSystem.ensure_stock(state, city)
	return city.name

func _resolve_poi(node: MapNode, state: GameState) -> String:
	var poi: PoiDef = DataLoader.pois.get(node.ref_id)
	if poi == null:
		return ""
	EventBus.poi_entered.emit(poi.id)
	if poi.lore_fragment_id != "":
		LoreSystem.unlock(state, poi.lore_fragment_id)
	return poi.title
