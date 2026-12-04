class_name Event
extends Resource

@export var name: String = "Unnamed Event"
@export var description: String = ""
@export var options: Array[Dictionary] = []


func is_valid() -> bool:
	if name == "" or options.is_empty():
		return false
	for opt in options:
		if typeof(opt) != TYPE_DICTIONARY:
			return false
		if not opt.has("label"):
			return false
	return true
