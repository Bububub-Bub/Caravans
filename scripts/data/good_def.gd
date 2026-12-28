extends RefCounted

var id: String = ""
var name: String = ""
var name_key: String = ""
var base_price: int = 1
var weight: int = 1
var category: String = ""
var illegal: bool = false
var tags: Array[String] = []

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	name = str(d.get("name", id))
	name_key = str(d.get("name_key", "GOOD_%s_NAME" % id))
	base_price = maxi(1, int(d.get("basePrice", 1)))
	weight = maxi(0, int(d.get("weight", 1)))
	category = str(d.get("category", "common"))
	illegal = bool(d.get("illegal", false))
	tags.clear()
	for t in d.get("tags", []):
		tags.append(str(t))
