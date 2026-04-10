extends Node

## GameState — central autoload for all player data, progression, and settings.
##
## Preserves backward-compatible API for existing scripts while adding:
##   Skill XP system, Growth stages, Title system, expanded Inventory,
##   generalized Quest system, Stats tracking, Settings, and Save export/import.

# ── Backward-compatible signals (existing UI scripts rely on these) ──────────
signal profile_changed
signal command_unlocked(command_id: String)
signal save_completed(success: bool)

# ── New signals ──────────────────────────────────────────────────────────────
signal xp_awarded(skill_id: String, amount: int)
signal level_up(skill_id: String, new_level: int, unlocks: Array)
signal growth_stage_changed(new_stage: String)

# ── Constants ────────────────────────────────────────────────────────────────

const SAVE_VERSION := "2.0"

## XP curve defaults — OSRS-inspired exponential growth.
## Early levels are quick; high levels require serious grinding.
## Level 1->2: 50 XP, Level 50->51: ~5.6K XP, Level 99->100: ~547K XP.
const BASE_XP := 50

## Growth stage thresholds  — keyed by minimum total_level
const GROWTH_STAGES := [
	{ "min": 1000, "id": "mythic_guardian" },
	{ "min": 500,  "id": "ascended_guide" },
	{ "min": 301,  "id": "elder_guide" },
	{ "min": 151,  "id": "wise_dog" },
	{ "min": 61,   "id": "brave_dog" },
	{ "min": 21,   "id": "young_pup" },
	{ "min": 0,    "id": "tiny_pup" },
]

## Maps growth stage id -> automatic title
const GROWTH_STAGE_TITLES := {
	"tiny_pup": "Pup",
	"young_pup": "Young Explorer",
	"brave_dog": "Brave Adventurer",
	"wise_dog": "Wise Wanderer",
	"elder_guide": "Elder Guide",
	"ascended_guide": "Ascended",
	"mythic_guardian": "Mythic Guardian",
}

## Per-skill title thresholds
const SKILL_TITLE_THRESHOLDS := [
	{ "level": 25,  "prefix": "Apprentice" },
	{ "level": 50,  "prefix": "Journeyman" },
	{ "level": 99,  "prefix": "Master" },
	{ "level": 499, "prefix": "Legend" },
	{ "level": 999, "prefix": "Mythic" },
]

## Per-skill display names (used in titles such as "Apprentice Pathfinder")
const SKILL_DISPLAY_NAMES := {
	"pathfinding":  "Pathfinder",
	"scouting":     "Scout",
	"construction": "Builder",
	"crafting":     "Crafter",
}

## Achievement titles (all skills must be >= threshold)
const ACHIEVEMENT_TITLE_THRESHOLDS := [
	{ "level": 999, "title": "Mythic Hound" },
	{ "level": 499, "title": "Alpha Hound" },
	{ "level": 99,  "title": "Beta Hound" },
	{ "level": 50,  "title": "Houndling" },
	{ "level": 25,  "title": "Pup" },
]

## Milestone levels that may carry unlock data (per-skill milestones defined below)
const MILESTONE_LEVELS := [5, 10, 15, 25, 50, 75, 99]

## Default per-skill milestone unlock definitions.
## Each skill maps milestone level -> array of { unlock_type, unlock_id }.
const SKILL_MILESTONES := {
	"pathfinding": {
		1:  [{ "unlock_type": "command", "unlock_id": "pwd" }],
		5:  [{ "unlock_type": "command", "unlock_id": "cd" }],
		15: [{ "unlock_type": "command", "unlock_id": "cd_shortcuts" }],
		25: [
			{ "unlock_type": "command", "unlock_id": "pushd_popd" },
			{ "unlock_type": "cosmetic", "unlock_id": "explorer_hat" },
		],
		50: [{ "unlock_type": "cosmetic", "unlock_id": "pathfinding_journeyman_badge" }],
		75: [{ "unlock_type": "cosmetic", "unlock_id": "pathfinding_adept_badge" }],
		99: [{ "unlock_type": "cape", "unlock_id": "pathfinding_cape" }],
	},
	"scouting": {
		1:  [{ "unlock_type": "command", "unlock_id": "ls" }],
		5:  [{ "unlock_type": "command", "unlock_id": "ls_l" }],
		15: [{ "unlock_type": "command", "unlock_id": "ls_a" }],
		25: [
			{ "unlock_type": "command", "unlock_id": "find" },
			{ "unlock_type": "cosmetic", "unlock_id": "magnifying_glass_charm" },
		],
		50: [{ "unlock_type": "cosmetic", "unlock_id": "scouting_journeyman_badge" }],
		75: [{ "unlock_type": "cosmetic", "unlock_id": "scouting_adept_badge" }],
		99: [{ "unlock_type": "cape", "unlock_id": "scouting_cape" }],
	},
	"construction": {
		1:  [{ "unlock_type": "command", "unlock_id": "touch" }],
		5:  [{ "unlock_type": "command", "unlock_id": "mkdir" }],
		15: [{ "unlock_type": "command", "unlock_id": "cp" }],
		25: [
			{ "unlock_type": "command", "unlock_id": "echo" },
			{ "unlock_type": "cosmetic", "unlock_id": "tool_belt" },
		],
		50: [{ "unlock_type": "cosmetic", "unlock_id": "construction_journeyman_badge" }],
		75: [{ "unlock_type": "cosmetic", "unlock_id": "construction_adept_badge" }],
		99: [{ "unlock_type": "cape", "unlock_id": "construction_cape" }],
	},
	"crafting": {
		1:  [{ "unlock_type": "command", "unlock_id": "mv" }],
		5:  [{ "unlock_type": "command", "unlock_id": "rm" }],
		15: [{ "unlock_type": "command", "unlock_id": "rmdir" }],
		25: [
			{ "unlock_type": "command", "unlock_id": "ln" },
			{ "unlock_type": "cosmetic", "unlock_id": "artisan_bandana" },
		],
		50: [{ "unlock_type": "cosmetic", "unlock_id": "crafting_journeyman_badge" }],
		75: [{ "unlock_type": "cosmetic", "unlock_id": "crafting_adept_badge" }],
		99: [{ "unlock_type": "cape", "unlock_id": "crafting_cape" }],
	},
}

## Legacy constants kept for backward compatibility with existing UI scripts
const COMMAND_TOOL_ITEMS := {
	"pwd": "compass_tool",
	"ls": "lantern_tool",
	"cd": "door_tool",
	"mv": "crate_tool",
}

const COMMAND_RARITY_ORDER := ["common", "rare", "legendary", "mythic"]

const COMMAND_RARITY_UPGRADE_COSTS := {
	"common": { "next_rarity": "rare", "purple_modules": 1, "boss_tokens": 3 },
	"rare": { "next_rarity": "legendary", "purple_modules": 2, "boss_tokens": 7 },
	"legendary": { "next_rarity": "mythic", "purple_modules": 5, "boss_tokens": 15 },
}

const COMMAND_HELPER_PROFILES := {
	"pwd": {
		"common": {},
		"rare": { "path_glow": true },
		"legendary": { "path_glow": true, "objective_nudge": true },
		"mythic": { "path_glow": true, "objective_nudge": true, "auto_hint": true },
	},
	"ls": {
		"common": {},
		"rare": { "pretty_output": true },
		"legendary": { "pretty_output": true, "objective_preview": true },
		"mythic": { "pretty_output": true, "objective_preview": true, "auto_hint": true },
	},
	"cd": {
		"common": {},
		"rare": { "full_path_labels": true },
		"legendary": { "full_path_labels": true, "sticky_quick_actions": true },
		"mythic": { "full_path_labels": true, "sticky_quick_actions": true, "auto_hint": true },
	},
	"mv": {
		"common": {},
		"rare": { "move_preview": true },
		"legendary": { "move_preview": true, "sticky_quick_actions": true },
		"mythic": { "move_preview": true, "sticky_quick_actions": true, "auto_hint": true },
	},
}

## Legacy milestone rewards (kept for skills_panel.gd backward compat)
const SKILL_MILESTONE_REWARDS := [
	{ "level": 5,  "rewards": { "purple_modules": 1 } },
	{ "level": 10, "rewards": { "item_id": "quarantine_crate", "item_amount": 1 } },
	{ "level": 25, "rewards": { "purple_modules": 2 } },
	{ "level": 50, "rewards": { "purple_modules": 2, "item_id": "quarantine_crate", "item_amount": 1 } },
	{ "level": 75, "rewards": { "purple_modules": 3 } },
	{ "level": 99, "rewards": { "purple_modules": 5, "item_id": "quarantine_crate", "item_amount": 1 } },
]

const QUEST_DEFAULTS := {
	"the_lost_files": {
		"status": "not_started",
		"creatures_helped": [],
		"boss_unlocked": false,
		"completed": false,
		"workshop_unlocked": false,
		"objectives": [],
	},
}

const SKILL_IDS := ["pathfinding", "scouting", "construction", "crafting"]

## Legacy skill name mapping (old name -> new id)
const LEGACY_SKILL_MAP := {
	"Paths": "pathfinding",
	"Sorting": "scouting",
	"Moving": "crafting",
	"Crafting": "crafting",
}

const DEFAULT_PROFILE := {
	# ── Profile basics ───────────────────────────────────────────────────────
	"player_name": "Pup",
	"linux_username": "pup",
	"presentation": "other",
	"fur_color": "gold",
	"current_region": "home_folder_forest",
	"current_directory": "/home/pup",
	"last_checkpoint": "home_folder_forest_spawn",
	"filesystem": {},

	# ── Commands (kept for backward compat) ──────────────────────────────────
	"unlocked_commands": ["pwd"],
	"command_rarities": { "pwd": "common" },

	# ── New skill XP system ──────────────────────────────────────────────────
	"skills": {
		"pathfinding":  { "level": 1, "current_xp": 0, "xp_to_next": 50 },
		"scouting":     { "level": 1, "current_xp": 0, "xp_to_next": 50 },
		"construction": { "level": 1, "current_xp": 0, "xp_to_next": 50 },
		"crafting":     { "level": 1, "current_xp": 0, "xp_to_next": 50 },
	},

	# ── Currencies ───────────────────────────────────────────────────────────
	"currencies": { "purple_modules": 0 },
	"boss_tokens": { "old_tanglestack": 0 },

	# ── Inventory (tools, materials, tokens, cosmetics) ──────────────────────
	"inventory": { "compass_tool": 1 },

	# ── Quests ───────────────────────────────────────────────────────────────
	"quests": {},
	"quest_flags": {
		"seen_arrival_intro": false,
		"met_wise_old_bob": false,
		"completed_first_creature_event": false,
		"seen_mv_terminal_lesson": false,
	},

	# ── Legacy skill milestones (backward compat) ───────────────────────────
	"skill_milestones": {
		"pathfinding": [],
		"scouting": [],
		"construction": [],
		"crafting": [],
		# Legacy keys kept so old saves don't crash
		"Paths": [],
		"Sorting": [],
		"Moving": [],
		"Crafting": [],
	},

	# ── Titles ───────────────────────────────────────────────────────────────
	"active_title": "",

	# ── Settings ─────────────────────────────────────────────────────────────
	"settings": {
		"age_mode": "young_explorer",
		"leaderboard_opt_in": false,
		"music_volume": 0.8,
		"sfx_volume": 1.0,
	},

	# ── Stats tracking ───────────────────────────────────────────────────────
	"stats": {
		"total_commands_used": 0,
		"command_counts": {},
		"boss_kill_counts": {},
		"expeditions_completed": 0,
		"total_play_time": 0.0,
	},

	# ── History log ──────────────────────────────────────────────────────────
	"history": [],
}


# ── Runtime state ────────────────────────────────────────────────────────────

var profile: Dictionary = DEFAULT_PROFILE.duplicate(true)

## Cached growth stage to detect changes
var _cached_growth_stage: String = "tiny_pup"


# ══════════════════════════════════════════════════════════════════════════════
#  LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	if SaveSystem.has_save():
		load_from_disk()
	else:
		profile = DEFAULT_PROFILE.duplicate(true)
	_cached_growth_stage = get_growth_stage()


func _process(delta: float) -> void:
	# Accumulate play time
	var stats: Dictionary = profile.get("stats", {})
	stats["total_play_time"] = float(stats.get("total_play_time", 0.0)) + delta
	profile["stats"] = stats


# ══════════════════════════════════════════════════════════════════════════════
#  SAVE / LOAD
# ══════════════════════════════════════════════════════════════════════════════

func load_from_disk() -> void:
	profile = _deep_merge(DEFAULT_PROFILE, SaveSystem.load_profile())
	_migrate_legacy_skills()
	_repair_profile()
	_cached_growth_stage = get_growth_stage()
	emit_signal("profile_changed")


func start_new_profile(player_name: String, presentation: String, fur_color: String) -> void:
	var clean_name := player_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Pup"

	var username := preview_username(clean_name)

	profile = _deep_merge(DEFAULT_PROFILE, {
		"player_name": clean_name,
		"linux_username": username,
		"presentation": presentation,
		"fur_color": fur_color,
		"current_directory": "/home/%s" % username,
		"filesystem": {},
		"unlocked_commands": ["pwd"],
		"command_rarities": { "pwd": "common" },
	})
	_cached_growth_stage = get_growth_stage()
	save()
	emit_signal("profile_changed")


func save() -> void:
	profile["save_version"] = SAVE_VERSION
	profile["last_saved"] = Time.get_unix_time_from_system()
	var success := SaveSystem.save_profile(profile)
	emit_signal("save_completed", success)


func export_save() -> String:
	profile["save_version"] = SAVE_VERSION
	profile["last_saved"] = Time.get_unix_time_from_system()
	return JSON.stringify(profile, "\t")


func import_save(json_string: String) -> bool:
	var json := JSON.new()
	var error := json.parse(json_string)
	if error != OK:
		return false
	var data = json.data
	if not data is Dictionary:
		return false
	profile = _deep_merge(DEFAULT_PROFILE, data as Dictionary)
	_migrate_legacy_skills()
	_repair_profile()
	_cached_growth_stage = get_growth_stage()
	save()
	emit_signal("profile_changed")
	return true


# ══════════════════════════════════════════════════════════════════════════════
#  PROFILE BASICS
# ══════════════════════════════════════════════════════════════════════════════

func preview_username(player_name: String) -> String:
	return _normalize_username(player_name)


func get_player_path() -> String:
	return "/home/%s" % profile.get("linux_username", "pup")


func get_current_directory() -> String:
	return str(profile.get("current_directory", get_player_path()))


func set_current_directory(path: String, autosave: bool = true) -> void:
	profile["current_directory"] = path
	if autosave:
		save()
	emit_signal("profile_changed")


func get_filesystem() -> Dictionary:
	return profile.get("filesystem", {})


func set_filesystem(filesystem: Dictionary, autosave: bool = true) -> void:
	profile["filesystem"] = filesystem
	if autosave:
		save()
	emit_signal("profile_changed")


# ══════════════════════════════════════════════════════════════════════════════
#  SKILL XP SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func _calc_xp_to_next(level: int) -> int:
	if level <= 1:
		return BASE_XP
	# OSRS-inspired: XP = floor(BASE_XP + BASE_XP * (2^(level/7) - 1))
	# Gives gentle early curve, exponential grind at high levels.
	return int(BASE_XP + BASE_XP * (pow(2.0, float(level) / 7.0) - 1.0))


func get_skill_level(skill_id: String) -> int:
	# Support both new and legacy skill names
	var resolved_id := _resolve_skill_id(skill_id)
	var skills: Dictionary = profile.get("skills", {})
	var skill_data = skills.get(resolved_id, null)
	if skill_data is Dictionary:
		return int(skill_data.get("level", 1))
	# Fallback for very old profiles that stored just an int
	if skill_data is int or skill_data is float:
		return int(skill_data)
	return 1


func get_skill_data(skill_id: String) -> Dictionary:
	var resolved_id := _resolve_skill_id(skill_id)
	var skills: Dictionary = profile.get("skills", {})
	var skill_data = skills.get(resolved_id, null)
	if skill_data is Dictionary:
		return skill_data.duplicate(true)
	var level := 1
	if skill_data is int or skill_data is float:
		level = int(skill_data)
	return { "level": level, "current_xp": 0, "xp_to_next": _calc_xp_to_next(level) }


func award_xp(skill_id: String, amount: int) -> Dictionary:
	var resolved_id := _resolve_skill_id(skill_id)
	var skills: Dictionary = profile.get("skills", {}).duplicate(true)
	var data: Dictionary = skills.get(resolved_id, { "level": 1, "current_xp": 0, "xp_to_next": BASE_XP }).duplicate(true)

	var old_level := int(data.get("level", 1))
	var current_xp := int(data.get("current_xp", 0)) + amount
	var xp_to_next := int(data.get("xp_to_next", _calc_xp_to_next(old_level)))
	var leveled_up := false
	var new_level := old_level
	var all_unlocks: Array = []

	# Process level-ups
	while current_xp >= xp_to_next:
		current_xp -= xp_to_next
		new_level += 1
		leveled_up = true
		xp_to_next = _calc_xp_to_next(new_level)

		# Check for milestone unlocks at this level
		var milestone_unlocks := _get_milestone_unlocks(resolved_id, new_level)
		all_unlocks.append_array(milestone_unlocks)

	data["level"] = new_level
	data["current_xp"] = current_xp
	data["xp_to_next"] = xp_to_next
	skills[resolved_id] = data
	profile["skills"] = skills

	# Grant legacy milestone rewards for levels crossed
	if new_level > old_level:
		_grant_skill_milestone_rewards(resolved_id, old_level, new_level)

	save()
	emit_signal("xp_awarded", resolved_id, amount)
	emit_signal("profile_changed")

	if leveled_up:
		emit_signal("level_up", resolved_id, new_level, all_unlocks)
		_check_growth_stage_change()

	return { "leveled_up": leveled_up, "new_level": new_level, "unlocks": all_unlocks }


## Legacy method — raises skill by full levels (backward compat for raise_skill calls)
func raise_skill(skill_id: String, amount: int = 1) -> void:
	var resolved_id := _resolve_skill_id(skill_id)
	var data := get_skill_data(resolved_id)
	var old_level := int(data.get("level", 1))
	var target_level := old_level + amount

	var skills: Dictionary = profile.get("skills", {}).duplicate(true)
	var skill_entry: Dictionary = skills.get(resolved_id, data).duplicate(true)
	skill_entry["level"] = target_level
	skill_entry["current_xp"] = 0
	skill_entry["xp_to_next"] = _calc_xp_to_next(target_level)
	skills[resolved_id] = skill_entry
	profile["skills"] = skills

	# Collect unlocks for all levels crossed
	var all_unlocks: Array = []
	for lvl in range(old_level + 1, target_level + 1):
		all_unlocks.append_array(_get_milestone_unlocks(resolved_id, lvl))

	_grant_skill_milestone_rewards(resolved_id, old_level, target_level)
	save()
	emit_signal("profile_changed")

	if target_level > old_level:
		emit_signal("level_up", resolved_id, target_level, all_unlocks)
		_check_growth_stage_change()


func _get_milestone_unlocks(skill_id: String, level: int) -> Array:
	var skill_milestones: Dictionary = SKILL_MILESTONES.get(skill_id, {})
	return skill_milestones.get(level, []).duplicate(true)


func _resolve_skill_id(skill_id: String) -> String:
	if LEGACY_SKILL_MAP.has(skill_id):
		return LEGACY_SKILL_MAP[skill_id]
	return skill_id


# ══════════════════════════════════════════════════════════════════════════════
#  GROWTH STAGE SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func get_total_level() -> int:
	var total := 0
	var skills: Dictionary = profile.get("skills", {})
	for sid in SKILL_IDS:
		var data = skills.get(sid, null)
		if data is Dictionary:
			total += int(data.get("level", 1))
		elif data is int or data is float:
			total += int(data)
		else:
			total += 1
	return total


func get_growth_stage() -> String:
	var total := get_total_level()
	for entry in GROWTH_STAGES:
		if total >= int(entry["min"]):
			return str(entry["id"])
	return "tiny_pup"


func _check_growth_stage_change() -> void:
	var current_stage := get_growth_stage()
	if current_stage != _cached_growth_stage:
		_cached_growth_stage = current_stage
		emit_signal("growth_stage_changed", current_stage)


# ══════════════════════════════════════════════════════════════════════════════
#  TITLE SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func get_earned_titles() -> Array[String]:
	var titles: Array[String] = []

	# Growth stage title
	var stage_title: String = GROWTH_STAGE_TITLES.get(get_growth_stage(), "Pup")
	if not titles.has(stage_title):
		titles.append(stage_title)

	# Per-skill titles
	for sid in SKILL_IDS:
		var lvl := get_skill_level(sid)
		var display_name: String = SKILL_DISPLAY_NAMES.get(sid, sid.capitalize())
		for threshold in SKILL_TITLE_THRESHOLDS:
			if lvl >= int(threshold["level"]):
				var title_str := "%s %s" % [str(threshold["prefix"]), display_name]
				if not titles.has(title_str):
					titles.append(title_str)

	# Achievement titles (all skills at threshold)
	for threshold in ACHIEVEMENT_TITLE_THRESHOLDS:
		var required_level := int(threshold["level"])
		var all_qualify := true
		for sid in SKILL_IDS:
			if get_skill_level(sid) < required_level:
				all_qualify = false
				break
		if all_qualify:
			var t: String = str(threshold["title"])
			if not titles.has(t):
				titles.append(t)

	return titles


func get_active_title() -> String:
	var stored: String = str(profile.get("active_title", ""))
	if stored.is_empty():
		return GROWTH_STAGE_TITLES.get(get_growth_stage(), "Pup")
	return stored


func set_active_title(title: String) -> void:
	profile["active_title"] = title
	save()
	emit_signal("profile_changed")


# ══════════════════════════════════════════════════════════════════════════════
#  COMMAND SYSTEM (backward compat)
# ══════════════════════════════════════════════════════════════════════════════

func has_command(command_id: String) -> bool:
	var unlocked: Array = profile.get("unlocked_commands", [])
	return unlocked.has(command_id)


func unlock_command(command_id: String) -> bool:
	if has_command(command_id):
		return false

	var unlocked: Array = profile.get("unlocked_commands", []).duplicate()
	unlocked.append(command_id)
	profile["unlocked_commands"] = unlocked

	var rarities: Dictionary = profile.get("command_rarities", {}).duplicate(true)
	if not rarities.has(command_id):
		rarities[command_id] = "common"
	profile["command_rarities"] = rarities
	_grant_command_tool(command_id)
	_append_history_entry("command", "Learned `%s`" % command_id, "Wise Old Bob added `%s` to the puppy's tool belt." % command_id)

	save()
	emit_signal("command_unlocked", command_id)
	emit_signal("profile_changed")
	return true


func get_command_rarity(command_id: String) -> String:
	var rarities: Dictionary = profile.get("command_rarities", {})
	return str(rarities.get(command_id, "common"))


func get_command_tool_item(command_id: String) -> String:
	return str(COMMAND_TOOL_ITEMS.get(command_id, ""))


func get_command_helper_profile(command_id: String) -> Dictionary:
	var rarity := get_command_rarity(command_id)
	var profiles: Dictionary = COMMAND_HELPER_PROFILES.get(command_id, {})
	return profiles.get(rarity, {}).duplicate(true)


func command_has_helper_feature(command_id: String, feature_id: String) -> bool:
	return bool(get_command_helper_profile(command_id).get(feature_id, false))


func get_command_upgrade_info(command_id: String, boss_id: String = "old_tanglestack") -> Dictionary:
	if not has_command(command_id):
		return { "ok": false, "reason": "locked", "message": "This command is still locked." }

	var current_rarity := get_command_rarity(command_id)
	if not COMMAND_RARITY_UPGRADE_COSTS.has(current_rarity):
		return { "ok": false, "reason": "maxed", "current_rarity": current_rarity, "message": "%s is already at its highest rarity." % command_id }

	var costs: Dictionary = COMMAND_RARITY_UPGRADE_COSTS.get(current_rarity, {})
	var needed_modules := int(costs.get("purple_modules", 0))
	var needed_tokens := int(costs.get("boss_tokens", 0))
	var has_modules := get_purple_module_count() >= needed_modules
	var has_tokens := get_boss_token_count(boss_id) >= needed_tokens

	return {
		"ok": has_modules and has_tokens,
		"reason": "ready" if has_modules and has_tokens else "missing_resources",
		"current_rarity": current_rarity,
		"next_rarity": str(costs.get("next_rarity", current_rarity)),
		"purple_modules": needed_modules,
		"boss_tokens": needed_tokens,
		"boss_id": boss_id,
		"message": "Upgrade %s from %s to %s." % [command_id, current_rarity, str(costs.get("next_rarity", current_rarity))],
	}


func upgrade_command_rarity(command_id: String, boss_id: String = "old_tanglestack") -> Dictionary:
	var upgrade_info := get_command_upgrade_info(command_id, boss_id)
	if not bool(upgrade_info.get("ok", false)):
		return upgrade_info

	var needed_modules := int(upgrade_info.get("purple_modules", 0))
	var needed_tokens := int(upgrade_info.get("boss_tokens", 0))
	if not _spend_purple_modules(needed_modules):
		return { "ok": false, "reason": "missing_modules", "message": "Not enough Purple Modules." }
	if not _spend_boss_tokens(boss_id, needed_tokens):
		# Refund modules
		var currencies: Dictionary = profile.get("currencies", {}).duplicate(true)
		currencies["purple_modules"] = int(currencies.get("purple_modules", 0)) + needed_modules
		profile["currencies"] = currencies
		return { "ok": false, "reason": "missing_tokens", "message": "Not enough boss tokens." }

	var rarities: Dictionary = profile.get("command_rarities", {}).duplicate(true)
	rarities[command_id] = str(upgrade_info.get("next_rarity", "common"))
	profile["command_rarities"] = rarities
	_append_history_entry("upgrade", "Upgraded `%s`" % command_id, "`%s` is now %s." % [command_id, str(upgrade_info.get("next_rarity", "common"))])
	save()
	emit_signal("profile_changed")

	upgrade_info["ok"] = true
	upgrade_info["message"] = "%s is now %s." % [command_id, str(upgrade_info.get("next_rarity", "common"))]
	return upgrade_info


func has_command_tool(command_id: String) -> bool:
	var item_id := get_command_tool_item(command_id)
	if item_id.is_empty():
		return false
	return get_item_count(item_id) > 0


func get_owned_command_tools(allowed_commands: Array = []) -> Array[String]:
	_ensure_inventory_defaults()
	var owned: Array[String] = []
	var command_ids: Array = profile.get("unlocked_commands", [])
	for command_id in command_ids:
		var command_text := str(command_id)
		if not allowed_commands.is_empty() and not allowed_commands.has(command_text):
			continue
		if has_command_tool(command_text):
			owned.append(command_text)
	return owned


# ══════════════════════════════════════════════════════════════════════════════
#  INVENTORY SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func get_inventory() -> Dictionary:
	_ensure_inventory_defaults()
	return profile.get("inventory", {})


func get_item_count(item_id: String) -> int:
	_ensure_inventory_defaults()
	var inventory: Dictionary = profile.get("inventory", {})
	return int(inventory.get(item_id, 0))


func add_item(item_id: String, amount: int = 1) -> void:
	_ensure_inventory_defaults()
	_change_inventory_count(item_id, amount)
	save()
	emit_signal("profile_changed")


func remove_item(item_id: String, amount: int = 1) -> bool:
	_ensure_inventory_defaults()
	if get_item_count(item_id) < amount:
		return false
	_change_inventory_count(item_id, -amount)
	save()
	emit_signal("profile_changed")
	return true


# ══════════════════════════════════════════════════════════════════════════════
#  CURRENCIES (backward compat)
# ══════════════════════════════════════════════════════════════════════════════

func add_purple_module(amount: int = 1) -> void:
	var currencies: Dictionary = profile.get("currencies", {}).duplicate(true)
	currencies["purple_modules"] = int(currencies.get("purple_modules", 0)) + amount
	profile["currencies"] = currencies
	save()
	emit_signal("profile_changed")


func get_purple_module_count() -> int:
	return int(profile.get("currencies", {}).get("purple_modules", 0))


func award_boss_token(boss_id: String, amount: int = 1) -> void:
	var tokens: Dictionary = profile.get("boss_tokens", {}).duplicate(true)
	tokens[boss_id] = int(tokens.get(boss_id, 0)) + amount
	profile["boss_tokens"] = tokens
	save()
	emit_signal("profile_changed")


func get_boss_token_count(boss_id: String) -> int:
	return int(profile.get("boss_tokens", {}).get(boss_id, 0))


# ══════════════════════════════════════════════════════════════════════════════
#  QUEST SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func get_quest_state(quest_id: String) -> Dictionary:
	_ensure_quest_defaults()
	return profile.get("quests", {}).get(quest_id, {}).duplicate(true)


func get_quest_status(quest_id: String) -> String:
	return str(get_quest_state(quest_id).get("status", "not_started"))


func start_quest(quest_id: String) -> void:
	_ensure_quest_defaults()
	var quests: Dictionary = profile.get("quests", {}).duplicate(true)
	var quest_state: Dictionary = quests.get(quest_id, {}).duplicate(true)
	if quest_state.is_empty():
		quest_state = QUEST_DEFAULTS.get(quest_id, { "status": "not_started", "objectives": [] }).duplicate(true)
	if str(quest_state.get("status", "not_started")) == "not_started":
		quest_state["status"] = "in_progress"
		quests[quest_id] = quest_state
		profile["quests"] = quests
		_append_history_entry("quest", "Started `%s`" % quest_id, "The puppy has begun this quest.")
		save()
		emit_signal("profile_changed")


func complete_quest(quest_id: String) -> void:
	_ensure_quest_defaults()
	var quests: Dictionary = profile.get("quests", {}).duplicate(true)
	var quest_state: Dictionary = quests.get(quest_id, {}).duplicate(true)
	if quest_state.is_empty():
		quest_state = QUEST_DEFAULTS.get(quest_id, {}).duplicate(true)
	quest_state["status"] = "completed"
	quest_state["completed"] = true
	quest_state["boss_unlocked"] = true
	quest_state["workshop_unlocked"] = true
	quests[quest_id] = quest_state
	profile["quests"] = quests
	_append_history_entry("quest", "Completed `%s`" % quest_id, "Wise Old Bob now trusts the puppy with the Command Workshop.")
	save()
	emit_signal("profile_changed")


func advance_quest_objective(quest_id: String, objective_index: int, amount: int = 1) -> Dictionary:
	_ensure_quest_defaults()
	var quests: Dictionary = profile.get("quests", {}).duplicate(true)
	var quest_state: Dictionary = quests.get(quest_id, {}).duplicate(true)
	var objectives: Array = quest_state.get("objectives", []).duplicate(true)

	if objective_index < 0 or objective_index >= objectives.size():
		return { "ok": false, "reason": "invalid_index" }

	var obj: Dictionary = objectives[objective_index].duplicate(true)
	var current := int(obj.get("current", 0))
	var required := int(obj.get("required", 1))
	obj["current"] = mini(current + amount, required)
	objectives[objective_index] = obj
	quest_state["objectives"] = objectives

	# Check if all objectives are met
	var all_complete := true
	for o in objectives:
		if int(o.get("current", 0)) < int(o.get("required", 1)):
			all_complete = false
			break

	quests[quest_id] = quest_state
	profile["quests"] = quests
	save()
	emit_signal("profile_changed")

	return { "ok": true, "objective": obj.duplicate(true), "all_complete": all_complete }


func record_quest_creature(quest_id: String, creature_id: String) -> Dictionary:
	_ensure_quest_defaults()
	var quests: Dictionary = profile.get("quests", {}).duplicate(true)
	var quest_state: Dictionary = quests.get(quest_id, {}).duplicate(true)
	if quest_state.is_empty():
		quest_state = QUEST_DEFAULTS.get(quest_id, {}).duplicate(true)

	var creatures: Array = quest_state.get("creatures_helped", []).duplicate()
	if not creatures.has(creature_id):
		creatures.append(creature_id)
		quest_state["creatures_helped"] = creatures
		if str(quest_state.get("status", "not_started")) == "not_started":
			quest_state["status"] = "in_progress"
		_append_history_entry("quest", "Helped `%s`" % creature_id, "Another file-creature found its way home.")

	if creatures.size() >= 3:
		quest_state["boss_unlocked"] = true
		if not bool(quest_state.get("completed", false)):
			quest_state["status"] = "boss_ready"

	quests[quest_id] = quest_state
	profile["quests"] = quests
	save()
	emit_signal("profile_changed")
	return quest_state.duplicate(true)


func is_quest_completed(quest_id: String) -> bool:
	return bool(get_quest_state(quest_id).get("completed", false))


func is_quest_boss_unlocked(quest_id: String) -> bool:
	return bool(get_quest_state(quest_id).get("boss_unlocked", false))


func is_workshop_unlocked(quest_id: String = "the_lost_files") -> bool:
	return bool(get_quest_state(quest_id).get("workshop_unlocked", false))


# ══════════════════════════════════════════════════════════════════════════════
#  FLAGS (backward compat)
# ══════════════════════════════════════════════════════════════════════════════

func has_flag(flag_id: String) -> bool:
	return bool(profile.get("quest_flags", {}).get(flag_id, false))


func set_flag(flag_id: String, value: bool = true) -> void:
	var flags: Dictionary = profile.get("quest_flags", {}).duplicate(true)
	flags[flag_id] = value
	profile["quest_flags"] = flags
	save()
	emit_signal("profile_changed")


# ══════════════════════════════════════════════════════════════════════════════
#  SETTINGS
# ══════════════════════════════════════════════════════════════════════════════

func get_setting(key: String, default_value = null):
	return profile.get("settings", {}).get(key, default_value)


func set_setting(key: String, value) -> void:
	var settings: Dictionary = profile.get("settings", {}).duplicate(true)
	settings[key] = value
	profile["settings"] = settings
	save()
	emit_signal("profile_changed")


func get_age_mode() -> String:
	return str(get_setting("age_mode", "young_explorer"))


func set_age_mode(mode: String) -> void:
	set_setting("age_mode", mode)


# ══════════════════════════════════════════════════════════════════════════════
#  STATS TRACKING
# ══════════════════════════════════════════════════════════════════════════════

func record_command_use(command_id: String) -> void:
	var stats: Dictionary = profile.get("stats", {}).duplicate(true)
	stats["total_commands_used"] = int(stats.get("total_commands_used", 0)) + 1
	var counts: Dictionary = stats.get("command_counts", {}).duplicate(true)
	counts[command_id] = int(counts.get(command_id, 0)) + 1
	stats["command_counts"] = counts
	profile["stats"] = stats


func record_boss_kill(boss_id: String) -> void:
	var stats: Dictionary = profile.get("stats", {}).duplicate(true)
	var counts: Dictionary = stats.get("boss_kill_counts", {}).duplicate(true)
	counts[boss_id] = int(counts.get(boss_id, 0)) + 1
	stats["boss_kill_counts"] = counts
	profile["stats"] = stats
	save()
	emit_signal("profile_changed")


func record_expedition_completed() -> void:
	var stats: Dictionary = profile.get("stats", {}).duplicate(true)
	stats["expeditions_completed"] = int(stats.get("expeditions_completed", 0)) + 1
	profile["stats"] = stats
	save()
	emit_signal("profile_changed")


func get_stat(key: String, default_value = 0):
	return profile.get("stats", {}).get(key, default_value)


# ══════════════════════════════════════════════════════════════════════════════
#  HISTORY / MILESTONES (backward compat)
# ══════════════════════════════════════════════════════════════════════════════

func get_skill_milestone_definitions() -> Array:
	return SKILL_MILESTONE_REWARDS.duplicate(true)


func get_claimed_skill_milestones(skill_id: String) -> Array:
	_ensure_progress_defaults()
	var resolved_id := _resolve_skill_id(skill_id)
	var milestones: Dictionary = profile.get("skill_milestones", {})
	# Check both resolved and original key
	if milestones.has(resolved_id):
		return milestones.get(resolved_id, []).duplicate()
	return milestones.get(skill_id, []).duplicate()


func get_history(limit: int = 20) -> Array:
	_ensure_progress_defaults()
	var history: Array = profile.get("history", [])
	if limit <= 0 or history.size() <= limit:
		return history.duplicate(true)
	return history.slice(0, limit)


func add_history_entry(entry_kind: String, title: String, body: String) -> void:
	_append_history_entry(entry_kind, title, body)
	save()
	emit_signal("profile_changed")


# ══════════════════════════════════════════════════════════════════════════════
#  PRIVATE HELPERS
# ══════════════════════════════════════════════════════════════════════════════

func _normalize_username(player_name: String) -> String:
	var candidate := player_name.to_lower().strip_edges().replace(" ", "_")
	var result := ""
	for index in range(candidate.length()):
		var code := candidate.unicode_at(index)
		var character := candidate.substr(index, 1)
		var is_letter := code >= 97 and code <= 122
		var is_number := code >= 48 and code <= 57
		if is_letter or is_number or code == 95:
			result += character
	if result.is_empty():
		return "pup"
	return result


func _deep_merge(base: Dictionary, overrides: Dictionary) -> Dictionary:
	var merged := base.duplicate(true)
	for key in overrides.keys():
		if merged.has(key) and merged[key] is Dictionary and overrides[key] is Dictionary:
			merged[key] = _deep_merge(merged[key], overrides[key])
		else:
			merged[key] = overrides[key]
	return merged


func _repair_profile() -> void:
	var username := str(profile.get("linux_username", "pup"))
	var home_path := "/home/%s" % username
	var current_directory := str(profile.get("current_directory", ""))
	if current_directory.is_empty() or (current_directory == "/home/pup" and username != "pup"):
		profile["current_directory"] = home_path
	if not profile.has("filesystem") or not profile["filesystem"] is Dictionary:
		profile["filesystem"] = {}
	if not profile.has("settings") or not profile["settings"] is Dictionary:
		profile["settings"] = DEFAULT_PROFILE["settings"].duplicate(true)
	if not profile.has("stats") or not profile["stats"] is Dictionary:
		profile["stats"] = DEFAULT_PROFILE["stats"].duplicate(true)
	_ensure_inventory_defaults()
	_ensure_quest_defaults()
	_ensure_progress_defaults()
	_ensure_skills_defaults()


func _migrate_legacy_skills() -> void:
	## Convert old flat-int skill entries to the new { level, current_xp, xp_to_next } format.
	var skills: Dictionary = profile.get("skills", {}).duplicate(true)
	var changed := false

	# Migrate legacy names (Paths->pathfinding, etc.)
	for old_name in LEGACY_SKILL_MAP.keys():
		if skills.has(old_name):
			var new_id: String = LEGACY_SKILL_MAP[old_name]
			var old_val = skills[old_name]
			var old_level := 1
			if old_val is int or old_val is float:
				old_level = int(old_val)
			elif old_val is Dictionary:
				old_level = int(old_val.get("level", 1))

			var existing = skills.get(new_id, null)
			var existing_level := 1
			if existing is Dictionary:
				existing_level = int(existing.get("level", 1))
			elif existing is int or existing is float:
				existing_level = int(existing)

			# Keep the higher level
			var best_level := maxi(old_level, existing_level)
			skills[new_id] = {
				"level": best_level,
				"current_xp": 0,
				"xp_to_next": _calc_xp_to_next(best_level),
			}
			skills.erase(old_name)
			changed = true

	# Ensure all current skills are dict format
	for sid in SKILL_IDS:
		var val = skills.get(sid, null)
		if val == null:
			skills[sid] = { "level": 1, "current_xp": 0, "xp_to_next": BASE_XP }
			changed = true
		elif val is int or val is float:
			var lvl := int(val)
			skills[sid] = { "level": lvl, "current_xp": 0, "xp_to_next": _calc_xp_to_next(lvl) }
			changed = true

	if changed:
		profile["skills"] = skills


func _ensure_skills_defaults() -> void:
	var skills: Dictionary = profile.get("skills", {})
	for sid in SKILL_IDS:
		if not skills.has(sid):
			skills[sid] = { "level": 1, "current_xp": 0, "xp_to_next": BASE_XP }
	profile["skills"] = skills


func _ensure_inventory_defaults() -> void:
	if not profile.has("inventory") or not profile["inventory"] is Dictionary:
		profile["inventory"] = {}
	for command_id in profile.get("unlocked_commands", []):
		_grant_command_tool(str(command_id))


func _grant_command_tool(command_id: String) -> void:
	var item_id := get_command_tool_item(command_id)
	if item_id.is_empty():
		return
	var inventory: Dictionary = profile.get("inventory", {})
	if int(inventory.get(item_id, 0)) < 1:
		inventory[item_id] = 1
	profile["inventory"] = inventory


func _change_inventory_count(item_id: String, amount: int) -> void:
	var inventory: Dictionary = profile.get("inventory", {}).duplicate(true)
	var new_amount := maxi(0, int(inventory.get(item_id, 0)) + amount)
	if new_amount == 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = new_amount
	profile["inventory"] = inventory


func _ensure_progress_defaults() -> void:
	if not profile.has("skill_milestones") or not profile["skill_milestones"] is Dictionary:
		profile["skill_milestones"] = {}
	var milestones: Dictionary = profile.get("skill_milestones", {})
	for skill_id in SKILL_IDS:
		if not milestones.has(skill_id) or not milestones[skill_id] is Array:
			milestones[skill_id] = []
	# Keep legacy keys too
	for legacy_key in ["Paths", "Sorting", "Moving", "Crafting"]:
		if not milestones.has(legacy_key) or not milestones[legacy_key] is Array:
			milestones[legacy_key] = []
	profile["skill_milestones"] = milestones

	if not profile.has("history") or not profile["history"] is Array:
		profile["history"] = []


func _ensure_quest_defaults() -> void:
	if not profile.has("quests") or not profile["quests"] is Dictionary:
		profile["quests"] = {}
	var quests: Dictionary = profile.get("quests", {}).duplicate(true)
	for quest_id in QUEST_DEFAULTS.keys():
		var defaults: Dictionary = QUEST_DEFAULTS.get(quest_id, {}).duplicate(true)
		if not quests.has(quest_id) or not quests[quest_id] is Dictionary:
			quests[quest_id] = defaults
		else:
			quests[quest_id] = _deep_merge(defaults, quests[quest_id])
	profile["quests"] = quests


func _grant_skill_milestone_rewards(skill_id: String, old_level: int, new_level: int) -> void:
	if new_level <= old_level:
		return
	_ensure_progress_defaults()

	var milestones: Dictionary = profile.get("skill_milestones", {}).duplicate(true)
	var claimed: Array = milestones.get(skill_id, []).duplicate()
	for milestone in SKILL_MILESTONE_REWARDS:
		var level := int(milestone.get("level", 0))
		if level <= old_level or level > new_level or claimed.has(level):
			continue

		claimed.append(level)
		var rewards: Dictionary = milestone.get("rewards", {})
		var reward_parts: Array[String] = []
		var purple_modules := int(rewards.get("purple_modules", 0))
		if purple_modules > 0:
			var currencies: Dictionary = profile.get("currencies", {}).duplicate(true)
			currencies["purple_modules"] = int(currencies.get("purple_modules", 0)) + purple_modules
			profile["currencies"] = currencies
			reward_parts.append("%d Purple Module%s" % [purple_modules, "" if purple_modules == 1 else "s"])

		var reward_item_id := str(rewards.get("item_id", ""))
		var reward_item_amount := int(rewards.get("item_amount", 0))
		if not reward_item_id.is_empty() and reward_item_amount > 0:
			_change_inventory_count(reward_item_id, reward_item_amount)
			var reward_name := reward_item_id.replace("_", " ").capitalize()
			if reward_item_id == "quarantine_crate":
				reward_name = "Quarantine Crate"
			reward_parts.append("%d %s" % [reward_item_amount, reward_name])

		_append_history_entry(
			"milestone",
			"%s reached %d" % [skill_id, level],
			"Milestone rewards: %s" % ", ".join(reward_parts)
		)

	milestones[skill_id] = claimed
	profile["skill_milestones"] = milestones


func _append_history_entry(entry_kind: String, title: String, body: String) -> void:
	_ensure_progress_defaults()
	var history: Array = profile.get("history", []).duplicate(true)
	history.push_front({
		"kind": entry_kind,
		"title": title,
		"body": body,
	})
	if history.size() > 40:
		history.resize(40)
	profile["history"] = history


func _spend_purple_modules(amount: int) -> bool:
	if amount <= 0:
		return true
	var currencies: Dictionary = profile.get("currencies", {}).duplicate(true)
	if int(currencies.get("purple_modules", 0)) < amount:
		return false
	currencies["purple_modules"] = int(currencies.get("purple_modules", 0)) - amount
	profile["currencies"] = currencies
	return true


func _spend_boss_tokens(boss_id: String, amount: int) -> bool:
	if amount <= 0:
		return true
	var tokens: Dictionary = profile.get("boss_tokens", {}).duplicate(true)
	if int(tokens.get(boss_id, 0)) < amount:
		return false
	tokens[boss_id] = int(tokens.get(boss_id, 0)) - amount
	profile["boss_tokens"] = tokens
	return true
