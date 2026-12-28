extends RefCounted

const ChoiceDef := preload("res://scripts/data/choice_def.gd")

var id: String = ""
var subtype: String = ""
var title: String = ""
var title_key: String = ""
var text: String = ""
var text_key: String = ""
var lore_fragment_id: String = ""
var choices: Array = []
var steps: Array = []

func apply_dict(d: Dictionary) -> void:
	steps = (d.get("steps", []) as Array).duplicate(true)
	id = str(d.get("id", ""))
	subtype = str(d.get("subtype", ""))
	title = str(d.get("title", id))
	title_key = str(d.get("title_key", "POI_%s_TITLE" % id))
	text = str(d.get("text", ""))
	text_key = str(d.get("text_key", "POI_%s_TEXT" % id))
	lore_fragment_id = str(d.get("loreFragmentId", ""))
	choices.clear()
	for c in d.get("choices", []):
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var choice = ChoiceDef.new()
		choice.apply_dict(c)
		if choice.label_key == "":
			choice.label_key = "POI_%s_CHOICE_%s" % [id, choice.id]
		if choice.result_text != "" and choice.result_text_key == "":
			choice.result_text_key = "POI_%s_RESULT_%s" % [id, choice.id]
		choices.append(choice)
