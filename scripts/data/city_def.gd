extends RefCounted

var id: String = ""
var name: String = ""
var name_key: String = ""
var faction: String = ""
var price_modifiers: Dictionary = {}
var buy_discount: float = 1.0
var sell_bonus: float = 1.0
var rumors: Array[String] = []
var rumor_keys: Array[String] = []
var lore_fragment_ids: Array[String] = []

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	name = str(d.get("name", id))
	name_key = str(d.get("name_key", "CITY_%s_NAME" % id))
	faction = str(d.get("faction", ""))
	price_modifiers = (d.get("priceModifiers", {}) as Dictionary).duplicate(true)
	buy_discount = float(d.get("buyDiscount", 1.0))
	sell_bonus = float(d.get("sellBonus", 1.0))
	rumors.clear()
	rumor_keys.clear()
	lore_fragment_ids.clear()
	var raw_rumors: Array = d.get("rumors", [])
	for i in raw_rumors.size():
		rumors.append(str(raw_rumors[i]))
	var raw_keys: Array = d.get("rumor_keys", [])
	for i in raw_keys.size():
		rumor_keys.append(str(raw_keys[i]))
	for i in rumors.size():
		if i >= rumor_keys.size():
			rumor_keys.append("RUMOR_%s_%d" % [id, i])
	for l in d.get("loreFragmentIds", []):
		lore_fragment_ids.append(str(l))
