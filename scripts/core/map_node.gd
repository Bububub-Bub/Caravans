extends RefCounted

var id: String = ""
var layer: int = 0
var index_in_layer: int = 0
var node_type: String = "poi"
var subtype: String = ""
var ref_id: String = ""
var next_ids: Array[String] = []
var visited: bool = false

func to_dict() -> Dictionary:
	return {
		"id": id, "layer": layer, "index": index_in_layer,
		"type": node_type, "subtype": subtype, "ref": ref_id,
		"next": next_ids.duplicate(), "visited": visited,
	}

func apply_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	layer = int(d.get("layer", 0))
	index_in_layer = int(d.get("index", 0))
	node_type = str(d.get("type", "poi"))
	subtype = str(d.get("subtype", ""))
	ref_id = str(d.get("ref", ""))
	visited = bool(d.get("visited", false))
	next_ids.clear()
	for x in d.get("next", []):
		next_ids.append(str(x))