extends RefCounted

var id: String = ""
var label: String = ""
var label_key: String = ""
var condition: String = "true"
var effects: Array[Dictionary] = []
var result_text: String = ""
var result_text_key: String = ""
var step_id: String = ""
var next_step_id: String = ""
var timer: int = 0

func apply_dict(d: Dictionary) -> void:
	step_id = str(d.get("step_id", ""))
	next_step_id = str(d.get("next_step_id", ""))
	timer = int(d.get("timer", 0))
	id = str(d.get("id", ""))
	label = str(d.get("label", id))
	label_key = str(d.get("label_key", "POI_%s_CHOICE_%s" % [str(d.get("_poi_id", "")), id]))
	condition = str(d.get("condition", "true"))
	result_text = str(d.get("resultText", ""))
	result_text_key = str(d.get("resultText_key", ""))
	effects.clear()
	for e in d.get("effects", []):
		if typeof(e) == TYPE_DICTIONARY:
			effects.append((e as Dictionary).duplicate(true))
