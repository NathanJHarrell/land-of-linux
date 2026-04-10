class_name MissionTracker
extends RefCounted
## Lightweight helper that tracks active mission progress.
## Mission state lives in GameState.profile under "missions.active" and
## "missions.cooldowns".  This class provides a clean API on top of that.

# ── Public API ───────────────────────────────────────────────────────────────

## Start tracking a mission.  mission_data should come straight from the
## module's missions.json entry.
static func start_mission(mission_id: String, mission_data: Dictionary) -> void:
	var missions := _get_missions_dict()
	var active: Dictionary = missions.get("active", {}).duplicate(true)
	active[mission_id] = {
		"progress": 0,
		"target": int(mission_data.get("target_count", 1)),
		"required_command": str(mission_data.get("required_command", "")),
		"rewards": mission_data.get("rewards", {}).duplicate(true),
		"cooldown_minutes": int(mission_data.get("cooldown_minutes", 30)),
	}
	missions["active"] = active
	_save_missions(missions)


## Increment progress on an active mission.  Returns the new progress dict.
static func record_progress(mission_id: String, amount: int = 1) -> Dictionary:
	var missions := _get_missions_dict()
	var active: Dictionary = missions.get("active", {}).duplicate(true)
	if not active.has(mission_id):
		return {}
	var entry: Dictionary = active[mission_id].duplicate(true)
	entry["progress"] = mini(int(entry.get("progress", 0)) + amount, int(entry.get("target", 1)))
	active[mission_id] = entry
	missions["active"] = active
	_save_missions(missions)
	return get_mission_progress(mission_id)


## Check whether the mission's target has been met.
static func is_mission_complete(mission_id: String) -> bool:
	var prog := get_mission_progress(mission_id)
	return bool(prog.get("complete", false))


## Return { current, target, complete } for a mission, or empty if not active.
static func get_mission_progress(mission_id: String) -> Dictionary:
	var missions := _get_missions_dict()
	var active: Dictionary = missions.get("active", {})
	if not active.has(mission_id):
		return {}
	var entry: Dictionary = active[mission_id]
	var current := int(entry.get("progress", 0))
	var target := int(entry.get("target", 1))
	return {
		"current": current,
		"target": target,
		"complete": current >= target,
	}


## Finish a mission: award XP, roll loot, start cooldown, remove from active.
## Returns a Dictionary with reward info: { xp, loot }.
static func complete_mission(mission_id: String) -> Dictionary:
	var missions := _get_missions_dict()
	var active: Dictionary = missions.get("active", {}).duplicate(true)
	if not active.has(mission_id):
		return {}
	var entry: Dictionary = active[mission_id].duplicate(true)

	# -- Award XP --
	var xp_rewards: Dictionary = entry.get("rewards", {}).get("xp", {})
	for skill_id in xp_rewards.keys():
		GameState.award_xp(str(skill_id), int(xp_rewards[skill_id]))

	# -- Roll loot --
	var loot_table_id: String = str(entry.get("rewards", {}).get("loot_table", ""))
	var loot: Array[Dictionary] = []
	if not loot_table_id.is_empty() and LootSystem.has_table(loot_table_id):
		loot = LootSystem.roll_loot(loot_table_id, GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	# -- Start cooldown --
	var cooldown_minutes := int(entry.get("cooldown_minutes", 30))
	var cooldowns: Dictionary = missions.get("cooldowns", {}).duplicate(true)
	cooldowns[mission_id] = Time.get_unix_time_from_system() + cooldown_minutes * 60.0
	missions["cooldowns"] = cooldowns

	# -- Remove from active --
	active.erase(mission_id)
	missions["active"] = active

	_save_missions(missions)

	return {
		"xp": xp_rewards.duplicate(),
		"loot": loot,
	}


## Check whether a mission is currently on cooldown.
static func is_on_cooldown(mission_id: String) -> bool:
	var missions := _get_missions_dict()
	var cooldowns: Dictionary = missions.get("cooldowns", {})
	if not cooldowns.has(mission_id):
		return false
	var expiry := float(cooldowns[mission_id])
	return Time.get_unix_time_from_system() < expiry


## Return seconds remaining on cooldown, or 0 if not on cooldown.
static func get_cooldown_remaining(mission_id: String) -> float:
	var missions := _get_missions_dict()
	var cooldowns: Dictionary = missions.get("cooldowns", {})
	if not cooldowns.has(mission_id):
		return 0.0
	var expiry := float(cooldowns[mission_id])
	var remaining := expiry - Time.get_unix_time_from_system()
	return maxf(0.0, remaining)


## Return all currently active mission ids.
static func get_active_missions() -> Array[String]:
	var missions := _get_missions_dict()
	var active: Dictionary = missions.get("active", {})
	var ids: Array[String] = []
	for key in active.keys():
		ids.append(str(key))
	return ids


## Check whether a given mission_id is currently active (accepted but not complete).
static func is_active(mission_id: String) -> bool:
	var missions := _get_missions_dict()
	return missions.get("active", {}).has(mission_id)


## Called when a creature encounter is resolved.  Checks all active missions
## to see if the encounter's required_command matches, and if so records progress.
## Returns an array of mission_ids that received progress.
static func check_encounter_progress(required_command: String) -> Array[String]:
	var progressed: Array[String] = []
	for mid in get_active_missions():
		var missions := _get_missions_dict()
		var entry: Dictionary = missions.get("active", {}).get(mid, {})
		if str(entry.get("required_command", "")) == required_command:
			record_progress(mid)
			progressed.append(mid)
	return progressed


# ── Private helpers ──────────────────────────────────────────────────────────

static func _get_missions_dict() -> Dictionary:
	var missions = GameState.profile.get("missions", null)
	if not missions is Dictionary:
		missions = { "active": {}, "cooldowns": {} }
		GameState.profile["missions"] = missions
	if not missions.has("active") or not missions["active"] is Dictionary:
		missions["active"] = {}
	if not missions.has("cooldowns") or not missions["cooldowns"] is Dictionary:
		missions["cooldowns"] = {}
	return missions


static func _save_missions(missions: Dictionary) -> void:
	GameState.profile["missions"] = missions
	GameState.save()
	GameState.emit_signal("profile_changed")
