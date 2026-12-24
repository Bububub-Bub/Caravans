extends RefCounted

var id: String = ""
var label: String = ""
var condition: String = "true"
var effects: Array[Dictionary] = []
var result_text: String = ""
var step_id: String = ""
var next_step_id: String = ""
var timer: int = 0

func apply_dict(d: Dictionary) -> void:
	step_id = str(d.get("step_id", ""))
	next_step_id = str(d.get("next_step_id", ""))
	timer = int(d.get("timer", 0))
	id = str(d.get("id", ""))
	label = str(d.get("label", id))
	condition = str(d.get("condition", "true"))
	result_text = str(d.get("resultText", ""))
	effects.clear()
	for e in d.get("effects", []):
		if typeof(e) == TYPE_DICTIONARY:
			effects.append((e as Dictionary).duplicate(true))
