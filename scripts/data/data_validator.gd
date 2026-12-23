extends Node

const KNOWN_EFFECTS := [
	"money", "inventory_add", "inventory_remove", "inventory_loss_random",
	"status_add", "status_remove", "lore_unlock", "reputation", "price_mod",
	"random", "choice",
]

func validate_all(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var goods: Dictionary = data.get("goods", {})
	var cities: Dictionary = data.get("cities", {})
	var pois: Dictionary = data.get("pois", {})
	var statuses: Dictionary = data.get("statuses", {})
	var lore: Dictionary = data.get("lore", {})

	for city in cities.values():
		for lid in city.lore_fragment_ids:
			if not lore.has(lid):
				errors.append("город %s ссылается на несуществующий лор %s" % [city.id, lid])
		for gid in city.price_modifiers.keys():
			if not goods.has(gid):
				errors.append("город %s: неизвестный товар %s" % [city.id, gid])

	for poi in pois.values():
		if poi.lore_fragment_id == "":
			errors.append("POI %s без loreFragmentId" % poi.id)
		elif not lore.has(poi.lore_fragment_id):
			errors.append("POI %s ссылается на несуществующий лор %s" % [poi.id, poi.lore_fragment_id])
		if poi.choices.is_empty():
			errors.append("POI %s без выборов" % poi.id)
		for choice in poi.choices:
			if choice.effects.is_empty():
				errors.append("POI %s / выбор %s: нет эффектов" % [poi.id, choice.id])
			if not ConditionParser.is_valid(choice.condition):
				errors.append("POI %s / выбор %s: невалидное условие '%s'" % [poi.id, choice.id, choice.condition])
			for e in choice.effects:
				var t := str(e.get("type", ""))
				if not KNOWN_EFFECTS.has(t):
					errors.append("POI %s: неизвестный эффект %s" % [poi.id, t])
				if t == "inventory_add" or t == "inventory_remove":
					var gid2 := str(e.get("goodId", ""))
					if not goods.has(gid2):
						errors.append("POI %s: неизвестный товар %s" % [poi.id, gid2])
				if t == "status_add" or t == "status_remove":
					var sid := str(e.get("statusId", ""))
					if not statuses.has(sid):
						errors.append("POI %s: неизвестный статус %s" % [poi.id, sid])

	for gid3 in goods.keys():
		var cheap := false
		var pricey := false
		for city in cities.values():
			var m := float(city.price_modifiers.get(gid3, 1.0))
			if m < 1.0:
				cheap = true
			if m > 1.2:
				pricey = true
		if not cheap or not pricey:
			errors.append("товар %s без арбитражной вилки между городами" % gid3)
	return errors