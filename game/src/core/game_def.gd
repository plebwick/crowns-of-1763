class_name GameDef
extends RefCounted
## A simple named definition loaded from data/common: a terrain type, culture
## or religion. Extra fields from the JSON stay available in `data`.

var index: int
var id: String
var name: String
var color: Color
var group: String
var data: Dictionary


func get_float(key: String, default := 1.0) -> float:
	return float(data.get(key, default))
