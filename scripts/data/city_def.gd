extends RefCounted

var id: String = ""
var name: String = ""
var faction: String = ""
var price_modifiers: Dictionary = {}
var buy_discount: float = 1.0
var sell_bonus: float = 1.0
var rumors: Array[String] = []
var lore_fragment_ids: Array[String] = []

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	name = str(d.get("name", id))
	faction = str(d.get("faction", ""))
	price_modifiers = (d.get("priceModifiers", {}) as Dictionary).duplicate(true)
	buy_discount = float(d.get("buyDiscount", 1.0))
	sell_bonus = float(d.get("sellBonus", 1.0))
	rumors.clear()
	lore_fragment_ids.clear()
	for r in d.get("rumors", []):
		rumors.append(str(r))
	for l in d.get("loreFragmentIds", []):
		lore_fragment_ids.append(str(l))