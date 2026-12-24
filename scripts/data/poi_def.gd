extends RefCounted

const ChoiceDef := preload("res://scripts/data/choice_def.gd")

var id: String = ""
var subtype: String = ""
var title: String = ""
var text: String = ""
var lore_fragment_id: String = ""
var choices: Array = []
var steps: Array = []

func apply_dict(d: Dictionary) -> void:
	steps = (d.get("steps", []) as Array).duplicate(true)
	id = str(d.get("id", ""))
	subtype = str(d.get("subtype", ""))
	title = str(d.get("title", id))
	text = str(d.get("text", ""))
	lore_fragment_id = str(d.get("loreFragmentId", ""))
	choices.clear()
	for c in d.get("choices", []):
		if typeof(c) == TYPE_DICTIONARY:
			var choice = ChoiceDef.new()
			choice.apply_dict(c)
			choices.append(choice)
