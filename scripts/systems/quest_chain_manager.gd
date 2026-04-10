class_name QuestChainManager
extends RefCounted

## QuestChainManager -- instantiated by a world scene to drive a linear quest
## chain loaded from a module's quests.json.  Tracks objective progress via
## GameState's quest storage and emits signals the world scene can react to.

# ── Signals ──────────────────────────────────────────────────────────────────
signal quest_started(quest_id: String)
signal quest_completed(quest_id: String, rewards: Dictionary)
signal chain_completed
signal objective_progressed(quest_id: String, objective_index: int, current: int, required: int)

# ── Internal state ───────────────────────────────────────────────────────────

## Ordered list of quest dictionaries (from quests.json "quests" array).
var _quests: Array = []

## Fast id -> quest lookup.
var _quest_map: Dictionary = {}

## Commands that each quest should unlock on completion (quest_id -> command).
## Built automatically from quest objectives during load_chain().
var _quest_unlock_commands: Dictionary = {}


# ══════════════════════════════════════════════════════════════════════════════
#  PUBLIC API
# ══════════════════════════════════════════════════════════════════════════════

func load_chain(quests_data: Dictionary) -> void:
	_quests = []
	_quest_map = {}
	_quest_unlock_commands = {}

	var raw_quests: Array = quests_data.get("quests", [])
	# Sort by chain_index to guarantee ordering.
	raw_quests = raw_quests.duplicate(true)
	raw_quests.sort_custom(func(a, b): return int(a.get("chain_index", 0)) < int(b.get("chain_index", 0)))

	for quest in raw_quests:
		var q: Dictionary = quest.duplicate(true)
		_quests.append(q)
		_quest_map[str(q.get("id", ""))] = q

	# Build command-unlock map from objectives.
	# A quest unlocks the command used in its objectives (single-command quests)
	# or nothing for multi-command review quests.
	_build_unlock_map()

	# Ensure GameState has storage structures for the chain.
	_ensure_chain_state()

	# If no active chain quest is stored yet, activate the first one.
	var active_id := _get_active_chain_quest_id()
	if active_id.is_empty() and not _quests.is_empty():
		_activate_quest(str(_quests[0].get("id", "")))


func get_current_quest() -> Dictionary:
	# Return the first non-completed quest in the chain.
	var completed := _get_completed_chain_ids()
	for quest in _quests:
		var qid := str(quest.get("id", ""))
		if not completed.has(qid):
			return quest.duplicate(true)
	return {}


func get_quest_by_id(quest_id: String) -> Dictionary:
	if _quest_map.has(quest_id):
		return _quest_map[quest_id].duplicate(true)
	return {}


func is_chain_complete() -> bool:
	var completed := _get_completed_chain_ids()
	for quest in _quests:
		if not completed.has(str(quest.get("id", ""))):
			return false
	return not _quests.is_empty()


func get_chain_progress() -> Dictionary:
	var completed := _get_completed_chain_ids()
	var current_index := 0
	var current_quest_id := ""
	for i in _quests.size():
		var qid := str(_quests[i].get("id", ""))
		if not completed.has(qid):
			current_index = i
			current_quest_id = qid
			break
		current_index = i
		current_quest_id = qid
	return {
		"current_index": current_index,
		"total": _quests.size(),
		"current_quest_id": current_quest_id,
	}


func record_command_use(command: String) -> void:
	var current := get_current_quest()
	if current.is_empty():
		return

	var quest_id := str(current.get("id", ""))
	var objectives: Array = current.get("objectives", [])
	var stored := _get_quest_objectives(quest_id)

	for i in objectives.size():
		var obj: Dictionary = objectives[i]
		if str(obj.get("type", "")) != "use_command":
			continue
		if str(obj.get("command", "")) != command:
			continue

		# Check stored progress.
		if i >= stored.size():
			continue
		var current_count := int(stored[i].get("current", 0))
		var required := int(stored[i].get("required", int(obj.get("count", 1))))
		if current_count >= required:
			continue

		# Advance via GameState.
		var result := GameState.advance_quest_objective(quest_id, i, 1)
		if bool(result.get("ok", false)):
			var new_current := int(result.get("objective", {}).get("current", 0))
			emit_signal("objective_progressed", quest_id, i, new_current, required)

	# No need to call check_quest_completion here -- the world scene decides
	# when to check / complete quests.


func check_quest_completion() -> Dictionary:
	var current := get_current_quest()
	if current.is_empty():
		return { "complete": false, "quest_id": "", "rewards": {}, "next_quest": "" }

	var quest_id := str(current.get("id", ""))
	var objectives: Array = current.get("objectives", [])
	var stored := _get_quest_objectives(quest_id)

	var all_met := true
	for i in objectives.size():
		if i >= stored.size():
			all_met = false
			break
		var cur := int(stored[i].get("current", 0))
		var req := int(stored[i].get("required", int(objectives[i].get("count", 1))))
		if cur < req:
			all_met = false
			break

	return {
		"complete": all_met,
		"quest_id": quest_id,
		"rewards": current.get("rewards", {}),
		"next_quest": str(current.get("next_quest", "")),
	}


func complete_current_quest() -> Dictionary:
	var current := get_current_quest()
	if current.is_empty():
		return {}

	var quest_id := str(current.get("id", ""))
	var rewards: Dictionary = current.get("rewards", {})

	# 1. Mark completed in GameState.
	_mark_quest_completed(quest_id)

	# 2. Award XP rewards.
	var xp_rewards: Dictionary = rewards.get("xp", {})
	for skill_id in xp_rewards.keys():
		var amount := int(xp_rewards[skill_id])
		if amount > 0:
			GameState.award_xp(skill_id, amount)

	# 3. Award item rewards.
	var item_rewards: Array = rewards.get("items", [])
	for item_entry in item_rewards:
		var item_id := str(item_entry.get("id", ""))
		if not item_id.is_empty():
			GameState.add_item(item_id, 1)

	# 4. Unlock command if applicable.
	var unlock_cmd := str(_quest_unlock_commands.get(quest_id, ""))
	if not unlock_cmd.is_empty():
		GameState.unlock_command(unlock_cmd)

	# 5. Determine next quest and pre-activate if exists.
	var next_quest_id := str(current.get("next_quest", ""))
	if not next_quest_id.is_empty() and next_quest_id != "null":
		_activate_quest(next_quest_id)

	GameState.save()

	var summary := {
		"quest_id": quest_id,
		"xp": xp_rewards,
		"items": item_rewards,
		"unlocked_command": unlock_cmd,
		"next_quest": next_quest_id,
	}

	emit_signal("quest_completed", quest_id, summary)

	# Check if the whole chain is now complete.
	if is_chain_complete():
		emit_signal("chain_completed")

	return summary


func start_next_quest() -> Dictionary:
	var current := get_current_quest()
	if current.is_empty():
		return {}
	var quest_id := str(current.get("id", ""))
	# Ensure it is activated (should already be from complete_current_quest).
	_activate_quest(quest_id)
	emit_signal("quest_started", quest_id)
	return current


func get_all_completed() -> Array[String]:
	var result: Array[String] = []
	for qid in _get_completed_chain_ids():
		result.append(str(qid))
	return result


# ══════════════════════════════════════════════════════════════════════════════
#  PRIVATE HELPERS
# ══════════════════════════════════════════════════════════════════════════════

func _ensure_chain_state() -> void:
	var quests: Dictionary = GameState.profile.get("quests", {}).duplicate(true)
	if not quests.has("completed_chain"):
		quests["completed_chain"] = []
	if not quests.has("active_chain_quest"):
		quests["active_chain_quest"] = ""

	# Ensure each quest in the chain has an objectives array in GameState.
	for quest in _quests:
		var qid := str(quest.get("id", ""))
		if qid.is_empty():
			continue
		if not quests.has(qid) or not quests[qid] is Dictionary:
			quests[qid] = {}
		var qstate: Dictionary = quests[qid]
		if not qstate.has("objectives") or not qstate["objectives"] is Array:
			# Build initial objectives array from quest definition.
			var objs: Array = []
			for obj_def in quest.get("objectives", []):
				objs.append({
					"current": 0,
					"required": int(obj_def.get("count", 1)),
				})
			qstate["objectives"] = objs
			quests[qid] = qstate

	GameState.profile["quests"] = quests


func _get_active_chain_quest_id() -> String:
	return str(GameState.profile.get("quests", {}).get("active_chain_quest", ""))


func _get_completed_chain_ids() -> Array:
	return GameState.profile.get("quests", {}).get("completed_chain", [])


func _get_quest_objectives(quest_id: String) -> Array:
	var quest_state = GameState.profile.get("quests", {}).get(quest_id, {})
	if quest_state is Dictionary:
		return quest_state.get("objectives", [])
	return []


func _activate_quest(quest_id: String) -> void:
	var quests: Dictionary = GameState.profile.get("quests", {}).duplicate(true)
	quests["active_chain_quest"] = quest_id

	# If the quest state doesn't exist yet, create it with initial objectives.
	if not quests.has(quest_id) or not quests[quest_id] is Dictionary:
		quests[quest_id] = {}
	var qstate: Dictionary = quests[quest_id]
	if not qstate.has("objectives") or not qstate["objectives"] is Array:
		var quest_def := get_quest_by_id(quest_id)
		var objs: Array = []
		for obj_def in quest_def.get("objectives", []):
			objs.append({
				"current": 0,
				"required": int(obj_def.get("count", 1)),
			})
		qstate["objectives"] = objs
		quests[quest_id] = qstate

	GameState.profile["quests"] = quests
	GameState.save()


func _mark_quest_completed(quest_id: String) -> void:
	var quests: Dictionary = GameState.profile.get("quests", {}).duplicate(true)
	var completed: Array = quests.get("completed_chain", []).duplicate()
	if not completed.has(quest_id):
		completed.append(quest_id)
	quests["completed_chain"] = completed
	GameState.profile["quests"] = quests


func _build_unlock_map() -> void:
	# Map of command -> true for commands the player starts with or has from
	# earlier in the chain.  We walk the chain in order; the first quest whose
	# objective introduces a *new* command becomes the quest that unlocks it.
	var known_commands: Dictionary = {}
	# Pre-seed with commands the player starts with (pwd).
	for cmd in GameState.profile.get("unlocked_commands", []):
		known_commands[str(cmd)] = true

	for quest in _quests:
		var qid := str(quest.get("id", ""))
		var objectives: Array = quest.get("objectives", [])
		# Gather all unique commands required by this quest's objectives.
		var quest_commands: Array[String] = []
		for obj in objectives:
			if str(obj.get("type", "")) == "use_command":
				var cmd := str(obj.get("command", ""))
				if not cmd.is_empty() and not quest_commands.has(cmd):
					quest_commands.append(cmd)

		# If this quest introduces exactly one new command, that's the unlock.
		# Multi-command review quests (like quest 10) don't unlock anything.
		if quest_commands.size() == 1:
			var cmd: String = quest_commands[0]
			if not known_commands.has(cmd):
				_quest_unlock_commands[qid] = cmd
				known_commands[cmd] = true
		elif quest_commands.size() > 1:
			# Still mark commands as known so later quests don't re-unlock them.
			for cmd in quest_commands:
				known_commands[cmd] = true
