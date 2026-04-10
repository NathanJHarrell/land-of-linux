extends Node

const SAVE_PATH := "user://save_1.json"

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_profile() -> Dictionary:
	if not has_save():
		return {}

	var raw := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed

	push_warning("Save data at %s was invalid. Falling back to defaults." % SAVE_PATH)
	return {}

func save_profile(profile: Dictionary) -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not open save file for writing: %s" % SAVE_PATH)
		return false

	file.store_string(JSON.stringify(profile, "\t"))
	return true
