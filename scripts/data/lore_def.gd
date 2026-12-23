extends RefCounted

var id: String = ""
var title: String = ""
var category: String = ""
var text: String = ""

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	title = str(d.get("title", id))
	category = str(d.get("category", "history"))
	text = str(d.get("text", ""))