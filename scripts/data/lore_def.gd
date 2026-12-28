extends RefCounted

var id: String = ""
var title: String = ""
var title_key: String = ""
var category: String = ""
var text: String = ""
var text_key: String = ""

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	title = str(d.get("title", id))
	title_key = str(d.get("title_key", "LORE_%s_TITLE" % id))
	category = str(d.get("category", "history"))
	text = str(d.get("text", ""))
	text_key = str(d.get("text_key", "LORE_%s_TEXT" % id))
