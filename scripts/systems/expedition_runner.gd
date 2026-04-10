extends RefCounted
## ExpeditionRunner -- manages a sequence of encounters forming an expedition run.
##
## Loads an expedition definition and its encounter pool, picks random encounters,
## and drives them one-by-one via EncounterEngine instances.

const EncounterEngineScript := preload("res://scripts/systems/encounter_engine.gd")

## Growth stage ordering for comparison (lowest to highest).
const GROWTH_STAGE_ORDER: Array[String] = [
	"tiny_pup", "young_pup", "brave_dog", "wise_dog",
	"elder_guide", "ascended_guide", "mythic_guardian",
]

# -- Internal state -------------------------------------------------------

var _expedition_data: Dictionary = {}
var _encounters_data: Dictionary = {}    # encounter id -> encounter definition
var _selected_encounters: Array[Dictionary] = []
var _engines: Array = []                 # EncounterEngine per encounter
var _current_index: int = 0
var _growth_stage: String = "tiny_pup"
var _started: bool = false
var _completed: bool = false
var _total_xp: Dictionary = {}           # skill_id -> accumulated xp
var _encounters_completed: int = 0

# =========================================================================
#  Public API
# =========================================================================

## Load expedition config and available encounter definitions.
## encounters_data should be a Dictionary mapping encounter id -> encounter definition,
## or the raw parsed encounters.json (with an "encounters" array).
func load_expedition(expedition_data: Dictionary, encounters_data: Dictionary) -> void:
	_expedition_data = expedition_data.duplicate(true)

	# Accept either { "encounters": [...] } or a flat id->def dictionary.
	_encounters_data = {}
	if encounters_data.has("encounters") and encounters_data["encounters"] is Array:
		for enc in encounters_data["encounters"]:
			if enc is Dictionary and enc.has("id"):
				_encounters_data[str(enc["id"])] = enc.duplicate(true)
	else:
		for key in encounters_data.keys():
			var val = encounters_data[key]
			if val is Dictionary:
				_encounters_data[str(key)] = val.duplicate(true)


## Pick random encounters from the pool, determine count, and return expedition context.
func start(growth_stage: String) -> Dictionary:
	_growth_stage = growth_stage
	_current_index = 0
	_completed = false
	_total_xp = {}
	_encounters_completed = 0
	_selected_encounters.clear()
	_engines.clear()

	# Determine encounter count.
	var count_cfg: Dictionary = _expedition_data.get("encounter_count", {})
	var count_min := int(count_cfg.get("min", 3))
	var count_max := int(count_cfg.get("max", count_min))
	var encounter_count := randi_range(count_min, count_max)

	# Build filtered pool -- only encounters whose min_growth_stage <= player's stage.
	var pool_ids: Array = _expedition_data.get("encounter_pool", [])
	var available: Array[Dictionary] = []
	for enc_id in pool_ids:
		var enc_def: Dictionary = _encounters_data.get(str(enc_id), {})
		if enc_def.is_empty():
			continue
		var enc_stage: String = str(enc_def.get("min_growth_stage", "tiny_pup"))
		if _stage_index(growth_stage) >= _stage_index(enc_stage):
			available.append(enc_def)

	if available.is_empty():
		# Fallback: use all pool entries regardless of stage.
		for enc_id in pool_ids:
			var enc_def: Dictionary = _encounters_data.get(str(enc_id), {})
			if not enc_def.is_empty():
				available.append(enc_def)

	# Pick encounters, allowing repeats if pool is smaller than count.
	available.shuffle()
	for i in range(encounter_count):
		var pick: Dictionary = available[i % available.size()].duplicate(true)
		_selected_encounters.append(pick)

	# Merge expedition-level tree config overrides into each encounter.
	var tree_cfg: Dictionary = _expedition_data.get("directory_tree_config", {})
	for enc in _selected_encounters:
		if not tree_cfg.is_empty():
			var enc_tree: Dictionary = enc.get("directory_tree", {})
			# Apply expedition depth/breadth/hidden overrides when not set on encounter.
			for key in ["include_hidden"]:
				if tree_cfg.has(key) and not enc_tree.has(key):
					enc_tree[key] = tree_cfg[key]
			if tree_cfg.has("depth"):
				var depth_cfg: Dictionary = tree_cfg["depth"]
				if not enc_tree.has("depth_min"):
					enc_tree["depth_min"] = int(depth_cfg.get("min", 1))
				if not enc_tree.has("depth_max"):
					enc_tree["depth_max"] = int(depth_cfg.get("max", 2))
			if tree_cfg.has("breadth"):
				var breadth_cfg: Dictionary = tree_cfg["breadth"]
				if not enc_tree.has("breadth_min"):
					enc_tree["breadth_min"] = int(breadth_cfg.get("min", 2))
				if not enc_tree.has("breadth_max"):
					enc_tree["breadth_max"] = int(breadth_cfg.get("max", 3))
			enc["directory_tree"] = enc_tree

	# Create an EncounterEngine for each selected encounter.
	for enc in _selected_encounters:
		var engine = EncounterEngineScript.new()
		engine.load_encounter(enc)
		engine.set_growth_stage(_growth_stage)
		_engines.append(engine)

	_started = true

	return {
		"expedition_id": str(_expedition_data.get("id", "")),
		"expedition_name": str(_expedition_data.get("name", "")),
		"encounter_count": _selected_encounters.size(),
		"growth_stage": _growth_stage,
	}


## Return the current encounter data (the raw definition dict).
func get_current_encounter() -> Dictionary:
	if _current_index < _selected_encounters.size():
		return _selected_encounters[_current_index]
	return {}


## Return the EncounterEngine for the current encounter.
func get_current_engine():
	if _current_index < _engines.size():
		return _engines[_current_index]
	return null


## Move to the next encounter. Returns false if the expedition is complete.
func advance() -> bool:
	# Record XP from the just-completed encounter.
	if _current_index < _engines.size():
		var engine = _engines[_current_index]
		if engine.is_complete():
			_encounters_completed += 1
			var results: Dictionary = engine.get_results()
			var xp_rewards: Dictionary = results.get("xp_rewards", {})
			for skill_id in xp_rewards.keys():
				var amount := int(xp_rewards[skill_id])
				_total_xp[str(skill_id)] = int(_total_xp.get(str(skill_id), 0)) + amount

	_current_index += 1
	if _current_index >= _selected_encounters.size():
		_completed = true
		return false
	return true


## Return progress info.
func get_progress() -> Dictionary:
	return {
		"current": _current_index + 1,
		"total": _selected_encounters.size(),
		"completed": _completed,
	}


## Return final expedition results.
func get_results() -> Dictionary:
	# Apply XP multiplier from expedition rewards.
	var rewards: Dictionary = _expedition_data.get("completion_rewards", {})
	var xp_mult := float(rewards.get("xp_multiplier", 1.0))
	var multiplied_xp: Dictionary = {}
	for skill_id in _total_xp.keys():
		multiplied_xp[str(skill_id)] = int(int(_total_xp[skill_id]) * xp_mult)

	return {
		"encounters_completed": _encounters_completed,
		"encounters_total": _selected_encounters.size(),
		"total_xp": multiplied_xp,
		"loot_table_id": str(rewards.get("bonus_loot_table", "")),
		"success": _encounters_completed == _selected_encounters.size(),
		"xp_multiplier": xp_mult,
	}


## Return the expedition data dictionary.
func get_expedition_data() -> Dictionary:
	return _expedition_data


# =========================================================================
#  Helpers
# =========================================================================

## Return the numeric index of a growth stage for comparison.
static func _stage_index(stage: String) -> int:
	var idx := GROWTH_STAGE_ORDER.find(stage)
	if idx == -1:
		return 0
	return idx


## Check if player_stage is at or above required_stage.
static func stage_meets_requirement(player_stage: String, required_stage: String) -> bool:
	return _stage_index(player_stage) >= _stage_index(required_stage)
