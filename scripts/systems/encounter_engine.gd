extends RefCounted
## Encounter Engine — instantiated per encounter.
## Generates randomized directory trees, runs commands via LinuxSim in a sandbox,
## validates objectives, and manages hints with difficulty scaling.

signal encounter_started(encounter_id: String)
signal command_executed(command: String, success: bool)
signal objective_complete(encounter_id: String)
signal hint_shown(hint_index: int, hint_text: String)

# -- Folder / file name pools for tree generation --

const FOLDER_NAME_POOL: Array[String] = [
	"Documents", "Downloads", "Pictures", "Music", "Videos", "Projects",
	"Notes", "Games", "Homework", "Stories", "Drawings", "Photos",
]

const HIDDEN_FOLDER_POOL: Array[String] = [
	".config", ".cache", ".local", ".secrets", ".backup", ".old",
]

const DECOY_FILE_POOL: Array[String] = [
	"readme.txt", "notes.txt", "todo.txt", "shopping_list.txt",
	"old_photo.png", "song.mp3", "video.mp4", "report.doc",
	"recipe.txt", "journal.txt", "letter.txt", "sketch.png",
]

# -- Difficulty presets keyed by growth stage --

const DIFFICULTY_TABLE: Dictionary = {
	"tiny_pup": {
		"depth_min": 1, "depth_max": 2,
		"breadth_min": 2, "breadth_max": 3,
		"include_hidden": false,
		"decoy_files": false,
		"symlinks": false,
		"auto_hint_delay": 5.0,
	},
	"young_pup": {
		"depth_min": 2, "depth_max": 3,
		"breadth_min": 2, "breadth_max": 4,
		"include_hidden": false,
		"decoy_files": false,
		"symlinks": false,
		"auto_hint_delay": 15.0,
	},
	"brave_dog": {
		"depth_min": 3, "depth_max": 4,
		"breadth_min": 2, "breadth_max": 4,
		"include_hidden": true,
		"decoy_files": false,
		"symlinks": false,
		"auto_hint_delay": -1.0,
	},
	"wise_dog": {
		"depth_min": 3, "depth_max": 5,
		"breadth_min": 3, "breadth_max": 5,
		"include_hidden": true,
		"decoy_files": true,
		"symlinks": false,
		"auto_hint_delay": -1.0,
	},
	"elder_guide": {
		"depth_min": 4, "depth_max": 6,
		"breadth_min": 3, "breadth_max": 5,
		"include_hidden": true,
		"decoy_files": true,
		"symlinks": true,
		"auto_hint_delay": -1.0,
	},
	"ascended_guide": {
		"depth_min": 5, "depth_max": 7,
		"breadth_min": 3, "breadth_max": 6,
		"include_hidden": true,
		"decoy_files": true,
		"symlinks": true,
		"auto_hint_delay": -1.0,
	},
	"mythic_guardian": {
		"depth_min": 6, "depth_max": 8,
		"breadth_min": 4, "breadth_max": 6,
		"include_hidden": true,
		"decoy_files": true,
		"symlinks": true,
		"auto_hint_delay": -1.0,
	},
}

# -- Internal state --

var _encounter_data: Dictionary = {}
var _encounter_id: String = ""
var _growth_stage: String = "tiny_pup"
var _sandbox_tree: Dictionary = {}
var _sandbox_cwd: String = "/"
var _target_file: String = ""
var _target_path: String = ""
var _objective_type: String = ""
var _complete: bool = false
var _commands_used: int = 0
var _hints_used: int = 0
var _hints: Array = []
var _xp_rewards: Dictionary = {}
var _loot_table_id: String = ""

# =========================================================================
#  Public API
# =========================================================================

## Returns difficulty configuration for the given growth stage.
func get_difficulty_config(growth_stage: String) -> Dictionary:
	if DIFFICULTY_TABLE.has(growth_stage):
		return DIFFICULTY_TABLE[growth_stage].duplicate()
	return DIFFICULTY_TABLE["tiny_pup"].duplicate()


## Generates a randomized directory tree matching the LinuxSim format.
## Config keys:
##   depth_min, depth_max   — tree depth range
##   breadth_min, breadth_max — children per directory range
##   include_hidden         — whether to add hidden folders
##   target_file            — filename to place (e.g. "acorn_stash.txt")
##   target_location        — sub-path under base where the target is placed
##   base_path              — root of the generated tree (e.g. "/home/pup")
##   decoy_files            — whether to scatter decoy files
func generate_tree(config: Dictionary) -> Dictionary:
	var depth_min: int = int(config.get("depth_min", 1))
	var depth_max: int = int(config.get("depth_max", 2))
	var breadth_min: int = int(config.get("breadth_min", 2))
	var breadth_max: int = int(config.get("breadth_max", 3))
	var include_hidden: bool = bool(config.get("include_hidden", false))
	var add_decoys: bool = bool(config.get("decoy_files", false))
	var base_path: String = str(config.get("base_path", "/home/pup"))
	var target_file: String = str(config.get("target_file", ""))
	var target_location: String = str(config.get("target_location", ""))

	# Build root node for the whole filesystem.
	var root := _make_dir("/")

	# Ensure base_path exists in the tree.
	_ensure_path(root, base_path)

	# Get the base node and populate children recursively.
	var base_node := _get_node(root, base_path)
	var max_depth: int = randi_range(depth_min, depth_max)
	var used_names: Array[String] = []
	_populate_dir(base_node, max_depth, 1, breadth_min, breadth_max, include_hidden, add_decoys, used_names)

	# Place the target file if specified.
	if not target_file.is_empty():
		var placement_path: String
		if not target_location.is_empty():
			placement_path = _join(base_path, target_location)
		else:
			# Pick a random leaf directory.
			placement_path = _pick_random_leaf_dir(root, base_path)
		_ensure_path(root, placement_path)
		var parent_node := _get_node(root, placement_path)
		var children: Dictionary = parent_node.get("children", {})
		children[target_file] = {
			"name": target_file,
			"type": "file",
			"kind": _guess_file_kind(target_file),
			"display_name": target_file,
		}
		parent_node["children"] = children

	return root


## Loads an encounter definition dictionary (parsed from JSON).
func load_encounter(encounter_data: Dictionary) -> void:
	_encounter_data = encounter_data
	_encounter_id = str(encounter_data.get("id", ""))
	_hints = Array(encounter_data.get("hints", []))
	var success_data: Dictionary = encounter_data.get("success", {})
	_xp_rewards = success_data.get("xp", {})
	_loot_table_id = str(success_data.get("loot_table", ""))
	_complete = false
	_commands_used = 0
	_hints_used = 0

	# Determine objective type — explicit or inferred from required_command.
	_objective_type = str(encounter_data.get("objective_type", ""))
	if _objective_type.is_empty():
		var cmd: String = str(encounter_data.get("required_command", ""))
		match cmd:
			"cd":
				_objective_type = "navigate_to"
			"ls":
				_objective_type = "find_file"
			"touch", "mkdir":
				_objective_type = "create_file"
			"mv":
				_objective_type = "move_file"
			"cp":
				_objective_type = "copy_file"
			"rm":
				_objective_type = "remove_file"
			_:
				_objective_type = "find_file"


## Sets the growth stage that governs difficulty scaling.
func set_growth_stage(stage: String) -> void:
	_growth_stage = stage


## Generates the sandbox tree, sets initial state, and returns encounter context.
func start() -> Dictionary:
	var tree_config := _build_tree_config()
	_sandbox_tree = generate_tree(tree_config)
	var base_path: String = str(tree_config.get("base_path", "/home/pup"))
	_sandbox_cwd = base_path

	_target_file = str(tree_config.get("target_file", ""))
	if not str(tree_config.get("target_location", "")).is_empty():
		_target_path = _join(base_path, str(tree_config.get("target_location", "")))
	else:
		_target_path = ""
		# Find the target file in the generated tree so we know where it landed.
		if not _target_file.is_empty():
			_target_path = _find_file_path(_sandbox_tree, _target_file, "/")

	_complete = false
	_commands_used = 0
	_hints_used = 0

	encounter_started.emit(_encounter_id)

	return {
		"encounter_id": _encounter_id,
		"description": str(_encounter_data.get("description", "")),
		"creature": str(_encounter_data.get("creature", "")),
		"creature_name": str(_encounter_data.get("creature_name", "")),
		"objective_type": _objective_type,
		"target_file": _target_file,
		"target_path": _target_path,
		"cwd": _sandbox_cwd,
		"filesystem": _sandbox_tree,
		"growth_stage": _growth_stage,
		"auto_hint_delay": get_auto_hint_delay(),
	}


## Submits a command string, executes it via LinuxSim in the sandbox, and checks
## whether the encounter objective has been met.
func submit_command(command_text: String) -> Dictionary:
	if _complete:
		return {
			"ok": false,
			"output": "This encounter is already complete.",
			"objective_met": true,
			"cwd": _sandbox_cwd,
		}

	_commands_used += 1

	var context := {
		"filesystem": _sandbox_tree,
		"cwd": _sandbox_cwd,
		"persist_state": false,
	}

	# Restrict to allowed commands if the encounter specifies one.
	var required_cmd: String = str(_encounter_data.get("required_command", ""))
	var allowed: Array = Array(_encounter_data.get("allowed_commands", []))
	if allowed.is_empty() and not required_cmd.is_empty():
		# Always allow pwd and ls alongside the required command for exploration.
		allowed = ["pwd", "ls", required_cmd]
	if not allowed.is_empty():
		context["allowed_commands"] = allowed

	var result: Dictionary = LinuxSim.execute(command_text, context)

	# Update sandbox state from result.
	_sandbox_tree = result.get("filesystem", _sandbox_tree)
	_sandbox_cwd = str(result.get("cwd", _sandbox_cwd))

	var cmd_ok: bool = result.get("ok", false)
	var obj_met := false
	if cmd_ok:
		obj_met = check_objective(result)
		if obj_met:
			_complete = true
			objective_complete.emit(_encounter_id)

	command_executed.emit(command_text, cmd_ok)

	return {
		"ok": cmd_ok,
		"output": str(result.get("output", "")),
		"objective_met": obj_met,
		"cwd": _sandbox_cwd,
		"command": str(result.get("command", "")),
		"args": result.get("args", []),
	}


## Returns a staged hint at the given index. Emits hint_shown.
func get_hint(hint_index: int) -> String:
	if hint_index < 0 or hint_index >= _hints.size():
		return ""
	var text: String = str(_hints[hint_index])
	if hint_index >= _hints_used:
		_hints_used = hint_index + 1
	hint_shown.emit(hint_index, text)
	return text


## Returns whether the encounter has been completed successfully.
func is_complete() -> bool:
	return _complete


## Returns final results for the encounter.
func get_results() -> Dictionary:
	return {
		"success": _complete,
		"xp_rewards": _xp_rewards.duplicate(),
		"loot_table_id": _loot_table_id,
		"commands_used": _commands_used,
		"hints_used": _hints_used,
	}


## Returns the auto-hint delay in seconds for the current growth stage,
## or -1.0 if hints are only available on request.
func get_auto_hint_delay() -> float:
	var cfg := get_difficulty_config(_growth_stage)
	return float(cfg.get("auto_hint_delay", -1.0))


## Checks whether the most recent command result satisfies the encounter objective.
func check_objective(command_result: Dictionary) -> bool:
	match _objective_type:
		"navigate_to":
			return _check_navigate_to(command_result)
		"find_file":
			return _check_find_file(command_result)
		"create_file":
			return _check_create_file(command_result)
		"move_file":
			return _check_move_file(command_result)
		"copy_file":
			return _check_copy_file(command_result)
		"remove_file":
			return _check_remove_file(command_result)
		_:
			return false

# =========================================================================
#  Objective checkers
# =========================================================================

func _check_navigate_to(result: Dictionary) -> bool:
	if str(result.get("command", "")) != "cd":
		return false
	if not result.get("ok", false):
		return false
	var cwd: String = str(result.get("cwd", ""))
	# Target path is the directory containing the target file, or explicit target.
	if not _target_path.is_empty() and cwd == _target_path:
		return true
	# Also match if there is a target file and the player navigated to its parent.
	if not _target_file.is_empty():
		var file_full := _find_file_path(_sandbox_tree, _target_file, "/")
		if not file_full.is_empty():
			var parent := _parent_of(file_full)
			if cwd == parent:
				return true
	return false


func _check_find_file(result: Dictionary) -> bool:
	if str(result.get("command", "")) != "ls":
		return false
	if not result.get("ok", false):
		return false
	# Check if the ls output/entries contain the target file.
	var entries: Array = Array(result.get("entries", []))
	if entries.has(_target_file):
		return true
	# Fallback: check the output string.
	var output: String = str(result.get("output", ""))
	if not _target_file.is_empty() and output.find(_target_file) != -1:
		return true
	return false


func _check_create_file(result: Dictionary) -> bool:
	var cmd: String = str(result.get("command", ""))
	if cmd != "touch" and cmd != "mkdir":
		return false
	if not result.get("ok", false):
		return false
	# Verify the target now exists in the sandbox tree.
	if not _target_file.is_empty():
		var search := _find_file_path(_sandbox_tree, _target_file, "/")
		return not search.is_empty()
	return true


func _check_move_file(result: Dictionary) -> bool:
	if str(result.get("command", "")) != "mv":
		return false
	if not result.get("ok", false):
		return false
	# The file should now exist at the target location.
	if not _target_path.is_empty() and not _target_file.is_empty():
		var expected := _join(_target_path, _target_file)
		var node := _get_node(_sandbox_tree, expected)
		return not node.is_empty()
	# Fallback: accept any successful mv.
	return true


func _check_copy_file(result: Dictionary) -> bool:
	if str(result.get("command", "")) != "cp":
		return false
	if not result.get("ok", false):
		return false
	if not _target_path.is_empty() and not _target_file.is_empty():
		var expected := _join(_target_path, _target_file)
		var node := _get_node(_sandbox_tree, expected)
		return not node.is_empty()
	return true


func _check_remove_file(result: Dictionary) -> bool:
	if str(result.get("command", "")) != "rm":
		return false
	if not result.get("ok", false):
		return false
	# The target file should no longer exist anywhere in the tree.
	if not _target_file.is_empty():
		var search := _find_file_path(_sandbox_tree, _target_file, "/")
		return search.is_empty()
	return true

# =========================================================================
#  Tree generation helpers
# =========================================================================

func _build_tree_config() -> Dictionary:
	var diff := get_difficulty_config(_growth_stage)
	var tree_def: Dictionary = _encounter_data.get("directory_tree", {})
	var base: String = str(tree_def.get("base", "/home/pup"))

	# Merge encounter-level folder list with extra pool for randomisation.
	var folders: Array = Array(tree_def.get("folders", []))
	var extra_pool: Array = Array(tree_def.get("extra_folder_pool", []))
	var randomize_folders: bool = bool(tree_def.get("randomize_folders", true))

	# If encounter supplies explicit folder lists, honour depth/breadth from the
	# encounter when present, otherwise fall back to difficulty settings.
	var cfg := {
		"depth_min": int(tree_def.get("depth_min", diff.get("depth_min", 1))),
		"depth_max": int(tree_def.get("depth_max", diff.get("depth_max", 2))),
		"breadth_min": int(tree_def.get("breadth_min", diff.get("breadth_min", 2))),
		"breadth_max": int(tree_def.get("breadth_max", diff.get("breadth_max", 3))),
		"include_hidden": bool(tree_def.get("include_hidden", diff.get("include_hidden", false))),
		"decoy_files": bool(tree_def.get("decoy_files", diff.get("decoy_files", false))),
		"base_path": base,
		"target_file": str(tree_def.get("target_file", "")),
		"target_location": str(tree_def.get("target_location", "")),
		"_folder_pool": folders,
		"_extra_pool": extra_pool,
		"_randomize": randomize_folders,
	}
	return cfg


func _populate_dir(
	node: Dictionary,
	max_depth: int,
	current_depth: int,
	breadth_min: int,
	breadth_max: int,
	include_hidden: bool,
	add_decoys: bool,
	used_names: Array[String],
) -> void:
	if current_depth > max_depth:
		return

	var children: Dictionary = node.get("children", {})
	var child_count: int = randi_range(breadth_min, breadth_max)

	# Pick folder names from the pool, avoiding duplicates.
	var available: Array[String] = []
	for n in FOLDER_NAME_POOL:
		if not used_names.has(n) and not children.has(n):
			available.append(n)
	available.shuffle()

	var created := 0
	for i in range(mini(child_count, available.size())):
		var folder_name: String = available[i]
		used_names.append(folder_name)
		var child := _make_dir(folder_name)
		children[folder_name] = child
		created += 1

		# Recurse deeper.
		if current_depth < max_depth:
			_populate_dir(child, max_depth, current_depth + 1, breadth_min, breadth_max, include_hidden, add_decoys, used_names)

	# Hidden folders — add one occasionally.
	if include_hidden and randf() < 0.4:
		var hidden_pool := HIDDEN_FOLDER_POOL.duplicate()
		hidden_pool.shuffle()
		for h in hidden_pool:
			if not children.has(h):
				var hidden := _make_dir(h)
				children[h] = hidden
				break

	# Decoy files — scatter a few in this directory.
	if add_decoys and randf() < 0.5:
		var decoy_count: int = randi_range(1, 3)
		var decoys := DECOY_FILE_POOL.duplicate()
		decoys.shuffle()
		for d_i in range(mini(decoy_count, decoys.size())):
			var fname: String = decoys[d_i]
			if not children.has(fname):
				children[fname] = {
					"name": fname,
					"type": "file",
					"kind": _guess_file_kind(fname),
					"display_name": fname,
				}

	# Occasional empty directories (no children added beyond creation).
	if created == 0 and current_depth < max_depth and randf() < 0.3:
		var empty_name := "Empty"
		if not children.has(empty_name):
			children[empty_name] = _make_dir(empty_name)

	node["children"] = children

# =========================================================================
#  Tree utility helpers (mirrors LinuxSim patterns)
# =========================================================================

func _make_dir(dir_name: String) -> Dictionary:
	return {
		"name": dir_name,
		"type": "dir",
		"children": {},
	}


func _ensure_path(tree: Dictionary, absolute_path: String) -> void:
	if absolute_path == "/":
		return
	var node := tree
	for segment in _split_path(absolute_path):
		var children: Dictionary = node.get("children", {})
		if not children.has(segment):
			children[segment] = _make_dir(segment)
			node["children"] = children
		node = children[segment]


func _get_node(tree: Dictionary, absolute_path: String) -> Dictionary:
	if absolute_path == "/":
		return tree
	var node := tree
	for segment in _split_path(absolute_path):
		var children: Dictionary = node.get("children", {})
		if not children.has(segment):
			return {}
		node = children[segment]
	return node


func _split_path(path: String) -> Array[String]:
	if path == "/":
		return []
	var tokens: Array[String] = []
	for segment in path.split("/", false):
		if not str(segment).is_empty():
			tokens.append(str(segment))
	return tokens


func _join(parent: String, child: String) -> String:
	if parent == "/":
		return "/%s" % child
	if child.begins_with("/"):
		return child
	return "%s/%s" % [parent, child]


func _parent_of(path: String) -> String:
	if path == "/":
		return "/"
	var segments := _split_path(path)
	if segments.size() <= 1:
		return "/"
	segments.resize(segments.size() - 1)
	return "/%s" % "/".join(segments)


func _pick_random_leaf_dir(tree: Dictionary, base_path: String) -> String:
	var leaves: Array[String] = []
	_collect_leaf_dirs(tree, base_path, "/", leaves)
	if leaves.is_empty():
		return base_path
	return leaves[randi() % leaves.size()]


func _collect_leaf_dirs(tree: Dictionary, base_path: String, current_path: String, results: Array[String]) -> void:
	var node := _get_node(tree, current_path)
	if node.is_empty():
		return
	if str(node.get("type", "")) != "dir":
		return
	# Only consider paths under base_path.
	if not current_path.begins_with(base_path) and current_path != "/":
		return

	var children: Dictionary = node.get("children", {})
	var has_child_dirs := false
	for child_name in children.keys():
		var child: Dictionary = children[child_name]
		if str(child.get("type", "")) == "dir":
			has_child_dirs = true
			var child_path := _join(current_path, str(child_name))
			_collect_leaf_dirs(tree, base_path, child_path, results)

	if not has_child_dirs and current_path.begins_with(base_path) and current_path != base_path:
		results.append(current_path)


func _find_file_path(tree: Dictionary, file_name: String, current_path: String) -> String:
	var node := _get_node(tree, current_path)
	if node.is_empty():
		return ""
	var children: Dictionary = node.get("children", {})
	for child_name in children.keys():
		if str(child_name) == file_name and str(children[child_name].get("type", "")) == "file":
			return _join(current_path, file_name)
		if str(children[child_name].get("type", "")) == "dir":
			var found := _find_file_path(tree, file_name, _join(current_path, str(child_name)))
			if not found.is_empty():
				return found
	return ""


func _guess_file_kind(filename: String) -> String:
	if filename.ends_with(".txt") or filename.ends_with(".doc") or filename.ends_with(".log"):
		return "text"
	if filename.ends_with(".png") or filename.ends_with(".jpg") or filename.ends_with(".jpeg"):
		return "image"
	if filename.ends_with(".mp3") or filename.ends_with(".wav") or filename.ends_with(".ogg"):
		return "audio"
	if filename.ends_with(".mp4") or filename.ends_with(".avi"):
		return "video"
	return "generic"
