extends RefCounted

const SAVE_PATH := "user://neon_dash_save.json"
const SCHEMA_VERSION := 1


static func load_high_score() -> int:
	if not FileAccess.file_exists(SAVE_PATH):
		return 0
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not read Neon Dash save: error %s" % FileAccess.get_open_error())
		return 0
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Neon Dash save is not a valid JSON object; using a fresh high score.")
		return 0
	var data: Dictionary = parsed
	var version := _integer_value(data.get("schema_version", 0))
	var saved_score := _integer_value(data.get("high_score", 0))
	if version < 0 or version > SCHEMA_VERSION:
		push_error("Neon Dash save has an unsupported schema version; using a fresh high score.")
		return 0
	if saved_score < 0:
		push_error("Neon Dash save has an invalid high score; using a fresh high score.")
		return 0
	return saved_score


static func _integer_value(value: Variant) -> int:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT and is_finite(value) and floorf(value) == value:
		return int(value)
	return -1


static func save_high_score(score: int) -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write Neon Dash save: error %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify({
		"schema_version": SCHEMA_VERSION,
		"high_score": maxi(score, 0)
	}, "\t"))
	file.flush()
	if file.get_error() != OK:
		push_error("Failed while writing Neon Dash save.")
		return false
	return true
