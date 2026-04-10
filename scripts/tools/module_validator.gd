@tool
class_name ModuleValidator
extends RefCounted
## Validates module JSON files for structural correctness and cross-references.

const REQUIRED_FILES: Array[String] = [
	"module.json",
	"skills.json",
	"encounters.json",
	"creatures.json",
	"quests.json",
	"missions.json",
	"expeditions.json",
	"items.json",
	"dialogue.json",
	"world.json",
]

const MODULE_REQUIRED_FIELDS: Array[String] = [
	"id",
	"name",
	"zone",
	"skills_introduced",
	"commands_introduced",
]

const ZONE_REQUIRED_FIELDS: Array[String] = [
	"fantasy_name",
	"real_path",
]

const SKILL_REQUIRED_FIELDS: Array[String] = [
	"id",
	"name",
	"description",
	"color",
]

const ENCOUNTER_REQUIRED_FIELDS: Array[String] = [
	"id",
]

const QUEST_REQUIRED_FIELDS: Array[String] = [
	"id",
]

const CREATURE_REQUIRED_FIELDS: Array[String] = [
	"id",
	"name",
]


static func validate_module(module_path: String) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []

	# Normalize path: ensure it ends without a trailing slash
	module_path = module_path.rstrip("/")

	# ------------------------------------------------------------------
	# 1. Check that all required files exist
	# ------------------------------------------------------------------
	var existing_files: Array[String] = []
	for file_name: String in REQUIRED_FILES:
		var file_path: String = module_path.path_join(file_name)
		if not FileAccess.file_exists(file_path):
			errors.append("Missing required file: %s" % file_name)
		else:
			existing_files.append(file_name)

	# ------------------------------------------------------------------
	# 2. Load and validate module.json
	# ------------------------------------------------------------------
	var module_data: Dictionary = {}
	var module_commands: Array = []
	var required_modules: Array = []

	if "module.json" in existing_files:
		var result: Dictionary = _load_json_file(module_path.path_join("module.json"))
		if result.error != "":
			errors.append("module.json parse error: %s" % result.error)
		else:
			module_data = result.data as Dictionary

			for field: String in MODULE_REQUIRED_FIELDS:
				if not module_data.has(field):
					errors.append("module.json missing required field: '%s'" % field)

			# Validate zone sub-fields
			if module_data.has("zone"):
				var zone: Variant = module_data.get("zone")
				if zone is Dictionary:
					for zf: String in ZONE_REQUIRED_FIELDS:
						if not (zone as Dictionary).has(zf):
							errors.append("module.json zone missing required field: '%s'" % zf)
				else:
					errors.append("module.json 'zone' must be a Dictionary")

			# Gather commands_introduced for cross-referencing
			if module_data.has("commands_introduced"):
				var cmds: Variant = module_data.get("commands_introduced")
				if cmds is Array:
					module_commands = cmds as Array
				else:
					errors.append("module.json 'commands_introduced' must be an Array")

			# Gather required_modules for cross-referencing
			if module_data.has("required_modules"):
				var reqs: Variant = module_data.get("required_modules")
				if reqs is Array:
					required_modules = reqs as Array

			# Validate skills_introduced is an array
			if module_data.has("skills_introduced"):
				var si: Variant = module_data.get("skills_introduced")
				if not (si is Array):
					errors.append("module.json 'skills_introduced' must be an Array")

	# ------------------------------------------------------------------
	# 3. Load and validate skills.json
	# ------------------------------------------------------------------
	var skill_ids: Array[String] = []
	var skill_commands: Array[String] = []

	if "skills.json" in existing_files:
		var result: Dictionary = _load_json_file(module_path.path_join("skills.json"))
		if result.error != "":
			errors.append("skills.json parse error: %s" % result.error)
		else:
			var data: Dictionary = result.data as Dictionary
			if not data.has("skills"):
				errors.append("skills.json missing top-level 'skills' array")
			else:
				var skills: Variant = data.get("skills")
				if not (skills is Array):
					errors.append("skills.json 'skills' must be an Array")
				else:
					var idx: int = 0
					for entry: Variant in skills as Array:
						if not (entry is Dictionary):
							errors.append("skills.json entry [%d] is not a Dictionary" % idx)
							idx += 1
							continue
						var skill: Dictionary = entry as Dictionary
						for field: String in SKILL_REQUIRED_FIELDS:
							if not skill.has(field):
								errors.append("skills.json entry [%d] missing required field: '%s'" % [idx, field])
						if skill.has("id"):
							skill_ids.append(str(skill.get("id")))
						# Check for commands array (via milestones)
						if not skill.has("milestones"):
							warnings.append("skills.json entry [%d] ('%s') has no 'milestones' array" % [idx, skill.get("id", "?")])
						else:
							var milestones: Variant = skill.get("milestones")
							if milestones is Array:
								for ms: Variant in milestones as Array:
									if ms is Dictionary:
										var msd: Dictionary = ms as Dictionary
										if msd.get("unlock_type", "") == "command" and msd.has("unlock_id"):
											skill_commands.append(str(msd.get("unlock_id")))
						idx += 1

	# ------------------------------------------------------------------
	# 4. Load and validate encounters.json
	# ------------------------------------------------------------------
	if "encounters.json" in existing_files:
		var result: Dictionary = _load_json_file(module_path.path_join("encounters.json"))
		if result.error != "":
			errors.append("encounters.json parse error: %s" % result.error)
		else:
			var data: Dictionary = result.data as Dictionary
			if not data.has("encounters"):
				errors.append("encounters.json missing top-level 'encounters' array")
			else:
				var encounters: Variant = data.get("encounters")
				if not (encounters is Array):
					errors.append("encounters.json 'encounters' must be an Array")
				else:
					var idx: int = 0
					for entry: Variant in encounters as Array:
						if not (entry is Dictionary):
							errors.append("encounters.json entry [%d] is not a Dictionary" % idx)
							idx += 1
							continue
						var enc: Dictionary = entry as Dictionary
						var enc_id: String = str(enc.get("id", "?"))

						# Required fields
						if not enc.has("id"):
							errors.append("encounters.json entry [%d] missing required field: 'id'" % idx)
						if not enc.has("description"):
							warnings.append("encounters.json '%s' missing 'description'" % enc_id)

						# Validate required_skill references a known skill
						if enc.has("required_skill"):
							var req_skill: String = str(enc.get("required_skill"))
							if skill_ids.size() > 0 and req_skill not in skill_ids:
								errors.append("encounters.json '%s' references unknown skill: '%s'" % [enc_id, req_skill])

						# Validate required_command is in module commands_introduced
						if enc.has("required_command"):
							var req_cmd: String = str(enc.get("required_command"))
							if module_commands.size() > 0 and req_cmd not in module_commands:
								warnings.append("encounters.json '%s' command '%s' not in module commands_introduced (may be from required module)" % [enc_id, req_cmd])

						# Validate success block exists with xp
						if not enc.has("success"):
							warnings.append("encounters.json '%s' missing 'success' block" % enc_id)
						else:
							var success: Variant = enc.get("success")
							if success is Dictionary:
								if not (success as Dictionary).has("xp"):
									warnings.append("encounters.json '%s' success block missing 'xp'" % enc_id)

						idx += 1

	# ------------------------------------------------------------------
	# 5. Load and validate quests.json
	# ------------------------------------------------------------------
	if "quests.json" in existing_files:
		var result: Dictionary = _load_json_file(module_path.path_join("quests.json"))
		if result.error != "":
			errors.append("quests.json parse error: %s" % result.error)
		else:
			var data: Dictionary = result.data as Dictionary
			if not data.has("quests"):
				errors.append("quests.json missing top-level 'quests' array")
			else:
				var quests: Variant = data.get("quests")
				if not (quests is Array):
					errors.append("quests.json 'quests' must be an Array")
				else:
					var idx: int = 0
					for entry: Variant in quests as Array:
						if not (entry is Dictionary):
							errors.append("quests.json entry [%d] is not a Dictionary" % idx)
							idx += 1
							continue
						var quest: Dictionary = entry as Dictionary
						var quest_id: String = str(quest.get("id", "?"))

						if not quest.has("id"):
							errors.append("quests.json entry [%d] missing required field: 'id'" % idx)
						if not quest.has("title") and not quest.has("name"):
							errors.append("quests.json '%s' missing required field: 'name' or 'title'" % quest_id)
						if not quest.has("objectives"):
							errors.append("quests.json '%s' missing required field: 'objectives'" % quest_id)
						else:
							var objectives: Variant = quest.get("objectives")
							if not (objectives is Array):
								errors.append("quests.json '%s' 'objectives' must be an Array" % quest_id)

						idx += 1

	# ------------------------------------------------------------------
	# 6. Load and validate creatures.json
	# ------------------------------------------------------------------
	if "creatures.json" in existing_files:
		var result: Dictionary = _load_json_file(module_path.path_join("creatures.json"))
		if result.error != "":
			errors.append("creatures.json parse error: %s" % result.error)
		else:
			var data: Dictionary = result.data as Dictionary
			if not data.has("creatures"):
				errors.append("creatures.json missing top-level 'creatures' array")
			else:
				var creatures: Variant = data.get("creatures")
				if not (creatures is Array):
					errors.append("creatures.json 'creatures' must be an Array")
				else:
					var idx: int = 0
					for entry: Variant in creatures as Array:
						if not (entry is Dictionary):
							errors.append("creatures.json entry [%d] is not a Dictionary" % idx)
							idx += 1
							continue
						var creature: Dictionary = entry as Dictionary

						if not creature.has("id"):
							errors.append("creatures.json entry [%d] missing required field: 'id'" % idx)
						if not creature.has("name"):
							errors.append("creatures.json entry [%d] missing required field: 'name'" % idx)

						idx += 1

	# ------------------------------------------------------------------
	# 7. Load and validate items.json (top-level structure)
	# ------------------------------------------------------------------
	if "items.json" in existing_files:
		var result: Dictionary = _load_json_file(module_path.path_join("items.json"))
		if result.error != "":
			errors.append("items.json parse error: %s" % result.error)
		else:
			var data: Dictionary = result.data as Dictionary
			if not data.has("items"):
				errors.append("items.json missing top-level 'items' array")
			else:
				var items: Variant = data.get("items")
				if not (items is Array):
					errors.append("items.json 'items' must be an Array")
				elif (items as Array).size() == 0:
					warnings.append("items.json 'items' array is empty")

	# ------------------------------------------------------------------
	# 8. Validate remaining files parse as valid JSON
	# ------------------------------------------------------------------
	for file_name: String in ["missions.json", "expeditions.json", "dialogue.json", "world.json"]:
		if file_name in existing_files:
			var result: Dictionary = _load_json_file(module_path.path_join(file_name))
			if result.error != "":
				errors.append("%s parse error: %s" % [file_name, result.error])

	# ------------------------------------------------------------------
	# 9. Cross-reference: skills_introduced vs skills.json
	# ------------------------------------------------------------------
	if module_data.has("skills_introduced") and module_data.get("skills_introduced") is Array:
		var introduced: Array = module_data.get("skills_introduced") as Array
		for skill_id: Variant in introduced:
			if str(skill_id) not in skill_ids and skill_ids.size() > 0:
				errors.append("module.json skills_introduced lists '%s' but it is not defined in skills.json" % str(skill_id))
		for sid: String in skill_ids:
			if sid not in introduced:
				warnings.append("skills.json defines skill '%s' not listed in module.json skills_introduced" % sid)

	# ------------------------------------------------------------------
	# Build result
	# ------------------------------------------------------------------
	var is_valid: bool = errors.size() == 0
	return {
		"valid": is_valid,
		"errors": errors,
		"warnings": warnings,
	}


static func validate_all_modules() -> Dictionary:
	var results: Dictionary = {}
	var modules_dir: String = "res://data/modules"

	var dir: DirAccess = DirAccess.open(modules_dir)
	if dir == null:
		results["_error"] = "Could not open modules directory: %s" % modules_dir
		return results

	dir.list_dir_begin()
	var dir_name: String = dir.get_next()
	while dir_name != "":
		if dir.current_is_dir() and not dir_name.begins_with("."):
			var module_path: String = modules_dir.path_join(dir_name)
			results[dir_name] = validate_module(module_path)
		dir_name = dir.get_next()
	dir.list_dir_end()

	return results


static func _load_json_file(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"data": {}, "error": "Could not open file: %s" % path}

	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_result: Error = json.parse(text)
	if parse_result != OK:
		return {"data": {}, "error": "Line %d: %s" % [json.get_error_line(), json.get_error_message()]}

	var data: Variant = json.get_data()
	if not (data is Dictionary):
		return {"data": {}, "error": "Top-level JSON must be an object (Dictionary)"}

	return {"data": data as Dictionary, "error": ""}
