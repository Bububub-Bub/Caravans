extends RefCounted

var id: String = ""
var name: String = ""
var kind: String = "buff"
var duration: int = 1
var duration_type: String = "moves"
var modifiers: Array[Dictionary] = []
var description: String = ""

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	name = str(d.get("name", id))
	kind = str(d.get("kind", "buff"))
	duration = maxi(1, int(d.get("duration", 1)))
	duration_type = str(d.get("durationType", "moves"))
	description = str(d.get("description", ""))
	modifiers.clear()
	for m in d.get("modifiers", []):
		if typeof(m) == TYPE_DICTIONARY:
			modifiers.append((m as Dictionary).duplicate(true))