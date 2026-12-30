class_name DataStore
extends RefCounted

static func load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DataStore: Failed to open " + path)
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataStore: Invalid JSON root in " + path)
		return {}
	return parsed

static func pick_text(value: Variant, audience: String) -> String:
	if typeof(value) == TYPE_STRING:
		return value
	if typeof(value) == TYPE_DICTIONARY:
		var d: Dictionary = value
		if d.has(audience):
			return str(d[audience])
		if d.has("self"):
			return str(d["self"])
		if d.size() > 0:
			return str(d.values()[0])
	return ""
