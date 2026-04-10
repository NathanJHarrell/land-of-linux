extends Node

signal modules_loaded

const MODULES_ROOT := "res://data/modules"

var modules: Dictionary = {}

func _ready() -> void:
	reload_modules()

func reload_modules() -> void:
	modules.clear()

	var dir := DirAccess.open(MODULES_ROOT)
	if dir == null:
		push_warning("No modules directory found at %s" % MODULES_ROOT)
		modules_loaded.emit()
		return

	dir.list_dir_begin()
	while true:
		var entry := dir.get_next()
		if entry.is_empty():
			break
		if entry.begins_with("."):
			continue
		if not dir.current_is_dir():
			continue

		var manifest_path := "%s/%s/module.json" % [MODULES_ROOT, entry]
		if not FileAccess.file_exists(manifest_path):
			continue

		var manifest = _load_json(manifest_path)
		if manifest is Dictionary:
			var module_id := str(manifest.get("id", entry))
			modules[module_id] = manifest

	dir.list_dir_end()
	modules_loaded.emit()

func get_module(module_id: String) -> Dictionary:
	return modules.get(module_id, {})

func get_all_modules() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for module_id in modules:
		result.append(modules[module_id])
	return result

func get_modules_by_skill(skill_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for module_id in modules:
		var manifest: Dictionary = modules[module_id]
		var skills: Array = manifest.get("skills_introduced", [])
		if skills.has(skill_id):
			result.append(manifest)
	return result

func load_module_content(module_id: String) -> Dictionary:
	var manifest := get_module(module_id)
	if manifest.is_empty():
		return {}

	var content_map: Dictionary = manifest.get("content", {})
	var result: Dictionary = {}
	for content_key in content_map:
		var path := str(content_map[content_key])
		if path.is_empty():
			continue
		# Support both old format (core_v1 with simple key->path mapping) and
		# new format (home_forest with full res:// paths). Both use the same
		# content dict structure, so we just load each referenced JSON file.
		if not FileAccess.file_exists(path):
			push_warning("Module '%s' missing content file for '%s': %s" % [module_id, content_key, path])
			continue
		var data = _load_json(path)
		result[content_key] = data
	return result

func get_content(module_id: String, content_key: String):
	var manifest := get_module(module_id)
	if manifest.is_empty():
		return {}

	var content_map: Dictionary = manifest.get("content", {})
	var path := str(content_map.get(content_key, ""))
	if path.is_empty():
		return {}

	return _load_json(path)

func _load_json(path: String):
	if not FileAccess.file_exists(path):
		push_warning("Missing JSON content file: %s" % path)
		return {}

	var raw := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(raw)
	if parsed == null and raw.strip_edges() != "null":
		push_warning("Could not parse JSON file: %s" % path)
		return {}

	return parsed
