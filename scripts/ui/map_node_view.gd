extends Control

var node_id: String = ""
var node_type: String = ""
var subtype: String = ""

signal node_clicked(node_id: String)

const CityDef := preload("res://scripts/data/city_def.gd")
const PoiDef := preload("res://scripts/data/poi_def.gd")
const MapNode := preload("res://scripts/core/map_node.gd")
