extends RefCounted

const GoodDef := preload("res://scripts/data/good_def.gd")

var seed: int = 0
var act: int = 1
var money: int = 100
var start_money: int = 100
var inventory: Array[Dictionary] = []
var inventory_capacity: int = 12
var reputation: Dictionary = {}
var statuses: Array[Dictionary] = []
var lore_discovered: Array[String] = []
var current_node_id: String = ""
var visited_nodes: Array[String] = []
var price_history: Dictionary = {}
var rng_counter: int = 0
var tutorial_seen_city: bool = false
var tutorial_seen_poi: bool = false
var rumors_bought: Array[String] = []
var merchant_stock: Dictionary = {}
var node_active: bool = false
var poi_done: bool = false
var poi_texts: Array = []
var poi_refusals: Array = []
var rested: bool = false
var trade_draft: Dictionary = {}
var ended: bool = false

func _find_slot(good_id: String) -> int:
	for i in inventory.size():
		if str(inventory[i].get("goodId", "")) == good_id:
			return i
	return -1

func inventory_count(good_id: String) -> int:
	var idx := _find_slot(good_id)
	return int(inventory[idx].get("qty", 0)) if idx >= 0 else 0

func inventory_free_slots() -> int:
	return inventory_capacity - inventory.size()

func inventory_add(good_id: String, qty: int) -> bool:
	if qty <= 0 or not DataLoader.goods.has(good_id):
		return false
	var idx := _find_slot(good_id)
	if idx >= 0:
		inventory[idx]["qty"] = int(inventory[idx]["qty"]) + qty
		EventBus.inventory_changed.emit()
		return true
	if inventory.size() >= inventory_capacity:
		return false
	inventory.append({"goodId": good_id, "qty": qty})
	EventBus.inventory_changed.emit()
	return true

func inventory_remove(good_id: String, qty: int) -> bool:
	if qty <= 0:
		return false
	var idx := _find_slot(good_id)
	if idx < 0 or int(inventory[idx]["qty"]) < qty:
		return false
	inventory[idx]["qty"] = int(inventory[idx]["qty"]) - qty
	if int(inventory[idx]["qty"]) <= 0:
		inventory.remove_at(idx)
	EventBus.inventory_changed.emit()
	return true

func inventory_total_weight() -> int:
	var total := 0
	for slot in inventory:
		var def: GoodDef = DataLoader.goods.get(str(slot.get("goodId", "")))
		if def != null:
			total += def.weight * int(slot.get("qty", 0))
	return total

func set_money(value: int) -> void:
	money = value
	EventBus.money_changed.emit(money)

func price_mod(city_id: String, good_id: String) -> float:
	var result := 1.0
	for entry in price_history.values():
		if typeof(entry) != TYPE_ARRAY:
			continue
		for mod in entry:
			if typeof(mod) != TYPE_DICTIONARY:
				continue
			if str(mod.get("cityId", "")) == city_id and str(mod.get("goodId", "")) == good_id:
				if str(mod.get("op", "mul")) == "mul":
					result *= float(mod.get("value", 1.0))
	return result

func to_dict() -> Dictionary:
	return {
		"seed": seed, "act": act, "money": money, "startMoney": start_money,
		"inventory": inventory.duplicate(true),
		"inventoryCapacity": inventory_capacity,
		"reputation": reputation.duplicate(true),
		"statuses": statuses.duplicate(true),
		"loreDiscovered": lore_discovered.duplicate(),
		"currentNodeId": current_node_id,
		"visitedNodes": visited_nodes.duplicate(),
		"priceHistory": price_history.duplicate(true),
		"rngCounter": rng_counter,
		"tutorialSeenCity": tutorial_seen_city,
		"tutorialSeenPoi": tutorial_seen_poi,
		"rumorsBought": rumors_bought.duplicate(),
		"merchantStock": merchant_stock.duplicate(true),
		"nodeActive": node_active,
		"poiDone": poi_done,
		"poiTexts": poi_texts.duplicate(),
		"poiRefusals": poi_refusals.duplicate(),
		"rested": rested,
		"tradeDraft": trade_draft.duplicate(true)
	}

func apply_dict(d: Dictionary) -> void:
	seed = int(d.get("seed", 0))
	act = int(d.get("act", 1))
	money = int(d.get("money", 100))
	start_money = int(d.get("startMoney", money))
	inventory_capacity = int(d.get("inventoryCapacity", 12))
	inventory.clear()
	reputation.clear()
	statuses.clear()
	lore_discovered.clear()
	visited_nodes.clear()
	rumors_bought.clear()
	price_history.clear()
	merchant_stock.clear()
	merchant_stock = (d.get("merchantStock", {}) as Dictionary).duplicate(true)

	reputation = (d.get("reputation", {}) as Dictionary).duplicate(true)
	price_history = (d.get("priceHistory", {}) as Dictionary).duplicate(true)
	for slot in d.get("inventory", []):
		if typeof(slot) == TYPE_DICTIONARY:
			inventory.append((slot as Dictionary).duplicate(true))
	for st in d.get("statuses", []):
		if typeof(st) == TYPE_DICTIONARY:
			statuses.append((st as Dictionary).duplicate(true))
	for l in d.get("loreDiscovered", []):
		lore_discovered.append(str(l))
	for v in d.get("visitedNodes", []):
		visited_nodes.append(str(v))
	for r in d.get("rumorsBought", []):
		rumors_bought.append(str(r))

	current_node_id = str(d.get("currentNodeId", ""))
	rng_counter = int(d.get("rngCounter", 0))
	tutorial_seen_city = bool(d.get("tutorialSeenCity", false))
	tutorial_seen_poi = bool(d.get("tutorialSeenPoi", false))
	node_active = bool(d.get("nodeActive", current_node_id != ""))
	poi_done = bool(d.get("poiDone", false))
	poi_texts = (d.get("poiTexts", []) as Array).duplicate()
	poi_refusals = (d.get("poiRefusals", []) as Array).duplicate()
	rested = bool(d.get("rested", false))
	trade_draft = (d.get("tradeDraft", {}) as Dictionary).duplicate(true)
	ended = false

func tick_price_mods() -> void:
	for key in price_history.keys():
		var entry: Variant = price_history[key]
		if typeof(entry) != TYPE_ARRAY:
			continue
		var mods: Array = entry
		for i in range(mods.size() - 1, -1, -1):
			var mod: Variant = mods[i]
			if typeof(mod) != TYPE_DICTIONARY:
				continue
			mod["remaining"] = int(mod.get("remaining", 0)) - 1
			if int(mod["remaining"]) <= 0:
				mods.remove_at(i)
		if mods.is_empty():
			price_history.erase(key)
