class_name DialogueSet
extends Resource
## Linear dialogue kept as data (GDD: "stored in text data") so lines can be edited or
## translated without touching scripts. Each key maps to the lines shown in one conversation.

@export var speaker: String = ""
@export var lines: Dictionary = {}  # StringName/String key -> PackedStringArray


func get_lines(key: StringName) -> Array[String]:
	var result: Array[String] = []
	var entry: Variant = lines.get(String(key), PackedStringArray())
	for line: String in entry:
		result.append(line)
	if result.is_empty():
		push_warning("DialogueSet '%s' has no lines for key '%s'." % [speaker, key])
	return result
