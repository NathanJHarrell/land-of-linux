class_name HotspotManager
extends RefCounted
## Manages hotspot encounter state for Wander & Discover mode.
##
## Tracks which hotspots have active encounters, handles refresh timers,
## picks random encounters from hotspot pools, and persists state in
## GameState.profile under "hotspot_states".

# ── Internal data ────────────────────────────────────────────────────────────

var _hotspots: Array = []           # Array of hotspot definitions from world.json
var _encounters: Dictionary = {}    # encounter_id -> encounter definition
var _creatures: Dictionary = {}     # creature_id -> creature definition


# ── Setup ────────────────────────────────────────────────────────────────────

## Load hotspot and encounter definitions from module data.
## world_data: parsed world.json (must contain "hotspots" array)
## encounters_data: parsed encounters.json (must contain "encounters" array)
## creatures_data: (optional) parsed creatures.json for creature info
func setup(world_data: Dictionary, encounters_data: Dictionary, creatures_data: Dictionary = {}) -> void:
	_hotspots = Array(world_data.get("hotspots", []))
	_encounters.clear()
	for enc in Array(encounters_data.get("encounters", [])):
		if enc is Dictionary:
			_encounters[str(enc.get("id", ""))] = enc
	_creatures.clear()
	for creature in Array(creatures_data.get("creatures", [])):
		if creature is Dictionary:
			_creatures[str(creature.get("id", ""))] = creature


# ── Active Encounters ────────────────────────────────────────────────────────

## Returns { hotspot_id: encounter_data } for every hotspot that currently has
## an active (not completed, not expired) encounter.
func get_active_hotspot_encounters() -> Dictionary:
	var result: Dictionary = {}
	var states := _get_states()
	for hotspot in _hotspots:
		var hid: String = str(hotspot.get("id", ""))
		if hid.is_empty():
			continue
		var state: Dictionary = states.get(hid, {})
		if state.is_empty():
			continue
		if bool(state.get("completed", false)):
			continue
		var enc_id: String = str(state.get("encounter_id", ""))
		if enc_id.is_empty():
			continue
		if _encounters.has(enc_id):
			result[hid] = _encounters[enc_id].duplicate(true)
	return result


## Returns the encounter data for a specific hotspot, or empty if none active.
func get_hotspot_encounter(hotspot_id: String) -> Dictionary:
	var states := _get_states()
	var state: Dictionary = states.get(hotspot_id, {})
	if state.is_empty() or bool(state.get("completed", false)):
		return {}
	var enc_id: String = str(state.get("encounter_id", ""))
	if enc_id.is_empty() or not _encounters.has(enc_id):
		return {}
	return _encounters[enc_id].duplicate(true)


# ── Refresh ──────────────────────────────────────────────────────────────────

## Pick a random encounter from the hotspot's pool, filtering by player's
## unlocked commands.  Returns the encounter data or empty if none available.
func refresh_hotspot(hotspot_id: String) -> Dictionary:
	var hotspot := _find_hotspot(hotspot_id)
	if hotspot.is_empty():
		return {}

	var pool: Array = Array(hotspot.get("encounter_pool", []))
	if pool.is_empty():
		return {}

	# Filter to encounters the player can attempt (has required command).
	var available: Array[Dictionary] = []
	for enc_id in pool:
		var enc_id_str := str(enc_id)
		if not _encounters.has(enc_id_str):
			continue
		var enc: Dictionary = _encounters[enc_id_str]
		var required_cmd: String = str(enc.get("required_command", ""))
		if required_cmd.is_empty() or GameState.has_command(required_cmd):
			available.append(enc)

	if available.is_empty():
		return {}

	# Pick a random encounter.
	var chosen: Dictionary = available[randi() % available.size()]
	var enc_id: String = str(chosen.get("id", ""))

	# Record state.
	var states := _get_states()
	states[hotspot_id] = {
		"encounter_id": enc_id,
		"spawned_at": Time.get_unix_time_from_system(),
		"completed": false,
	}
	_save_states(states)

	return chosen.duplicate(true)


## Check timestamps and refresh any hotspots past their refresh_minutes.
## Returns a list of hotspot IDs that were refreshed.
func refresh_all_expired() -> Array[String]:
	var refreshed: Array[String] = []
	var states := _get_states()
	var now := Time.get_unix_time_from_system()

	for hotspot in _hotspots:
		var hid: String = str(hotspot.get("id", ""))
		if hid.is_empty():
			continue
		var refresh_minutes: float = float(hotspot.get("refresh_minutes", 15))
		var state: Dictionary = states.get(hid, {})

		var needs_refresh := false
		if state.is_empty():
			# Never spawned yet.
			needs_refresh = true
		elif bool(state.get("completed", false)):
			# Completed — check if enough time has passed since completion.
			var completed_at: float = float(state.get("completed_at", 0.0))
			if completed_at <= 0.0 or (now - completed_at) >= refresh_minutes * 60.0:
				needs_refresh = true
		else:
			# Active but not completed — check if it has been sitting too long
			# (optional: encounters stay until completed or manually refreshed).
			pass

		if needs_refresh:
			var result := refresh_hotspot(hid)
			if not result.is_empty():
				refreshed.append(hid)

	return refreshed


# ── Completion ───────────────────────────────────────────────────────────────

## Mark the encounter at a hotspot as completed and record the timestamp.
func mark_completed(hotspot_id: String) -> void:
	var states := _get_states()
	var state: Dictionary = states.get(hotspot_id, {}).duplicate(true)
	state["completed"] = true
	state["completed_at"] = Time.get_unix_time_from_system()
	states[hotspot_id] = state
	_save_states(states)


# ── Time Queries ─────────────────────────────────────────────────────────────

## Returns seconds until the next refresh for a completed hotspot, or 0.0 if
## it is already ready or has an active encounter.
func get_time_until_refresh(hotspot_id: String) -> float:
	var hotspot := _find_hotspot(hotspot_id)
	if hotspot.is_empty():
		return 0.0

	var states := _get_states()
	var state: Dictionary = states.get(hotspot_id, {})
	if state.is_empty() or not bool(state.get("completed", false)):
		return 0.0

	var refresh_minutes: float = float(hotspot.get("refresh_minutes", 15))
	var completed_at: float = float(state.get("completed_at", 0.0))
	if completed_at <= 0.0:
		return 0.0

	var elapsed := Time.get_unix_time_from_system() - completed_at
	var remaining := (refresh_minutes * 60.0) - elapsed
	return maxf(0.0, remaining)


# ── Creature Info ────────────────────────────────────────────────────────────

## Returns creature data for a given creature id, or empty.
func get_creature(creature_id: String) -> Dictionary:
	return _creatures.get(creature_id, {}).duplicate(true)


# ── Private Helpers ──────────────────────────────────────────────────────────

func _find_hotspot(hotspot_id: String) -> Dictionary:
	for hotspot in _hotspots:
		if str(hotspot.get("id", "")) == hotspot_id:
			return hotspot
	return {}


func _get_states() -> Dictionary:
	var states = GameState.profile.get("hotspot_states", null)
	if not states is Dictionary:
		states = {}
		GameState.profile["hotspot_states"] = states
	return states


func _save_states(states: Dictionary) -> void:
	GameState.profile["hotspot_states"] = states
