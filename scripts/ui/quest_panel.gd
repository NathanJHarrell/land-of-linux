extends Control

signal closed

const UI_TEXT := preload("res://scripts/ui/ui_text.gd")
const CARD_SCENE := preload("res://scenes/ui/card.tscn")

var current_event: Dictionary = {}
var quest_data: Dictionary = {}
var world_data: Dictionary = {}
var _closing := false

@onready var quest_title_label: Label = $Dimmer/Panel/VBox/Scroll/Content/QuestTitleLabel
@onready var status_label: Label = $Dimmer/Panel/VBox/Scroll/Content/StatusLabel
@onready var objective_label: Label = $Dimmer/Panel/VBox/Scroll/Content/ObjectiveLabel
@onready var progress_label: Label = $Dimmer/Panel/VBox/Scroll/Content/ProgressLabel
@onready var checklist_cards: VBoxContainer = $Dimmer/Panel/VBox/Scroll/Content/ChecklistCards
@onready var advance_label: Label = $Dimmer/Panel/VBox/Scroll/Content/AdvanceLabel
@onready var rewards_label: Label = $Dimmer/Panel/VBox/Scroll/Content/RewardsLabel

func configure(options: Dictionary = {}) -> void:
	current_event = options.get("current_event", {}).duplicate(true)
	if is_node_ready():
		_refresh()

func _ready() -> void:
	$Dimmer/Panel/VBox/CloseButton.pressed.connect(_on_close_button_pressed)
	GameState.profile_changed.connect(_refresh)
	_refresh()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _refresh() -> void:
	quest_data = ModuleRegistry.get_content("core_v1", "quests")
	world_data = ModuleRegistry.get_content("core_v1", "world")

	for child in checklist_cards.get_children():
		child.queue_free()

	# Try new quest chain format first, then fall back to legacy
	var has_chain_quests := _build_chain_quests()

	# Always show legacy "the_lost_files" quest for backward compatibility
	_build_legacy_lost_files_quest(has_chain_quests)


# ── New Quest Chain Format ───────────────────────────────────────────────────

func _build_chain_quests() -> bool:
	## Build cards for quests following the new chain format (quests.json "quests" array).
	## Returns true if any chain quests were found and displayed.
	var quests_array: Array = quest_data.get("quests", []) if quest_data is Dictionary else []
	if quests_array.is_empty():
		return false

	var found_any := false
	var active_quests: Array = []
	var completed_quests: Array = []

	for quest_def in quests_array:
		if not quest_def is Dictionary:
			continue
		var quest_id := str(quest_def.get("id", ""))
		if quest_id.is_empty():
			continue
		var state := GameState.get_quest_state(quest_id)
		var status := str(state.get("status", "not_started"))
		if status == "completed":
			completed_quests.append({"def": quest_def, "state": state})
		elif status == "in_progress" or status == "boss_ready":
			active_quests.append({"def": quest_def, "state": state})

	if active_quests.is_empty() and completed_quests.is_empty():
		return false

	# ── Active Quests ────────────────────────────────────────────────────
	for entry in active_quests:
		found_any = true
		_build_active_quest_card(entry["def"], entry["state"])

	# ── Completed Quests ─────────────────────────────────────────────────
	if not completed_quests.is_empty():
		var separator_card: UICard = CARD_SCENE.instantiate()
		separator_card.configure({
			"title": "-- Completed Quests --",
			"style_variant": "done",
		})
		checklist_cards.add_child(separator_card)

		for entry in completed_quests:
			found_any = true
			var quest_def: Dictionary = entry["def"]
			var title_text := str(quest_def.get("title", str(quest_def.get("id", "Quest"))))
			var card: UICard = CARD_SCENE.instantiate()
			card.configure({
				"title": "[Done] %s" % _process_tags(title_text),
				"style_variant": "done",
			})
			checklist_cards.add_child(card)

	return found_any


func _build_active_quest_card(quest_def: Dictionary, state: Dictionary) -> void:
	var quest_id := str(quest_def.get("id", ""))
	var title_text := str(quest_def.get("title", quest_id))
	var description := str(quest_def.get("description", ""))
	var objectives: Array = quest_def.get("objectives", [])
	var state_objectives: Array = state.get("objectives", [])

	# Quest title card
	var title_card: UICard = CARD_SCENE.instantiate()
	title_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_card.configure({
		"title": _process_tags(title_text),
		"body": _process_tags(description),
		"style_variant": "current",
	})
	checklist_cards.add_child(title_card)

	# Objective cards with progress bars
	for i in range(objectives.size()):
		var obj_def: Dictionary = objectives[i] if objectives[i] is Dictionary else {}
		var obj_desc := str(obj_def.get("description", "Objective %d" % (i + 1)))
		var required := int(obj_def.get("count", obj_def.get("required", 1)))

		# Try to get progress from state objectives
		var current := 0
		if i < state_objectives.size() and state_objectives[i] is Dictionary:
			current = int(state_objectives[i].get("current", 0))

		var is_done := current >= required
		var marker := "[Done]" if is_done else "[ ]"
		var variant := "done" if is_done else "default"

		var obj_card: UICard = CARD_SCENE.instantiate()
		obj_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		obj_card.configure({
			"title": "%s %s" % [marker, _process_tags(obj_desc)],
			"body": "%d / %d" % [current, required],
			"progress_value": current,
			"progress_max": required,
			"style_variant": variant,
		})
		checklist_cards.add_child(obj_card)


# ── Legacy "the_lost_files" Quest ────────────────────────────────────────────

func _build_legacy_lost_files_quest(chain_quests_shown: bool) -> void:
	var quest: Dictionary = quest_data.get("the_lost_files", {})
	if quest.is_empty() and chain_quests_shown:
		# No legacy quest data and chain quests are shown, skip
		return

	var state: Dictionary = GameState.get_quest_state("the_lost_files")
	var status := str(state.get("status", "not_started"))
	var helped: Array = state.get("creatures_helped", [])
	var required: Array = _required_creature_ids(quest)

	# If chain quests are already shown, add a separator
	if chain_quests_shown:
		var sep_card: UICard = CARD_SCENE.instantiate()
		sep_card.configure({
			"title": "-- Main Story Quest --",
			"style_variant": "default",
		})
		checklist_cards.add_child(sep_card)

	quest_title_label.text = str(quest.get("title", "The Lost Files"))
	status_label.text = "Status: %s" % _status_text(status)
	objective_label.text = _process_tags(str(quest.get("summary", "Help the lost file-creatures find their folders.")))
	progress_label.text = _progress_text(status, helped, required)
	advance_label.text = _advance_text(status, helped, required)
	rewards_label.text = _rewards_text(status)

	checklist_cards.add_child(_build_check_card("Meet Wise Old Bob", GameState.has_flag("met_wise_old_bob"), not GameState.has_flag("met_wise_old_bob")))

	for creature_id in required:
		var event_data := _find_world_event(str(creature_id))
		var creature_name := str(event_data.get("name", creature_id))
		var is_done := helped.has(creature_id)
		var is_current: bool = (not is_done) and _current_target_creature_id(status, helped, required) == creature_id
		checklist_cards.add_child(_build_check_card("Help %s" % creature_name, is_done, is_current))

	var boss_ready := GameState.is_quest_boss_unlocked("the_lost_files") or GameState.is_quest_completed("the_lost_files")
	var boss_done := GameState.is_quest_completed("the_lost_files")
	checklist_cards.add_child(_build_check_card("Face Old Tanglestack", boss_done, boss_ready and not boss_done))
	checklist_cards.add_child(_build_check_card("Unlock the Command Workshop", GameState.is_workshop_unlocked("the_lost_files"), false))


# ── Helpers ──────────────────────────────────────────────────────────────────

func _process_tags(text: String) -> String:
	## Process [cmd]...[/cmd] tags in text via CommandLabel.
	if text.find("[cmd]") != -1:
		return CommandLabel.process_command_tags(text)
	return text

func _required_creature_ids(quest: Dictionary) -> Array:
	var ids: Array = []
	for creature_id in quest.get("required_creatures", []):
		ids.append(str(creature_id))
	return ids

func _status_text(status: String) -> String:
	match status:
		"not_started":
			return "Not Started"
		"in_progress":
			return "In Progress"
		"boss_ready":
			return "Boss Ready"
		"completed":
			return "Completed"
		_:
			return status.capitalize()

func _progress_text(status: String, helped: Array, required: Array) -> String:
	if status == "not_started":
		return "No file-creatures have been helped yet."
	if status == "completed":
		return "Quest complete. %d/%d file-creatures were helped and the workshop is open." % [helped.size(), required.size()]
	return "File-creatures helped: %d/%d" % [helped.size(), required.size()]

func _advance_text(status: String, helped: Array, required: Array) -> String:
	if status == "not_started":
		return "Talk to Wise Old Bob to begin The Lost Files."
	if status == "boss_ready":
		return "All three file-creatures are safe. Head to Old Tanglestack and contain him with %s." % UI_TEXT.command("mv")
	if status == "completed":
		return "Open the Command Workshop to improve helper rarities, or replay creature events and boss encounters."

	var target_creature_id := _current_target_creature_id(status, helped, required)
	if target_creature_id.is_empty():
		return "Keep exploring the forest and check with Wise Old Bob."

	var event_data := _find_world_event(target_creature_id)
	var event_name := str(event_data.get("name", target_creature_id))
	var required_command := str(event_data.get("required_command", "pwd"))
	var command_hint := "Use %s." % UI_TEXT.command(required_command)
	if required_command == "cd":
		command_hint = "Use %s until you reach %s." % [
			UI_TEXT.command("cd"),
			UI_TEXT.path(LinuxSim.format_path(str(event_data.get("required_destination", "/home/<user>"))))
		]
	elif required_command == "ls":
		command_hint = "Use %s to spot the right folder." % UI_TEXT.command("ls")
	elif required_command == "pwd":
		command_hint = "Use %s to confirm where you are." % UI_TEXT.command("pwd")

	var event_hint := ""
	if not current_event.is_empty() and str(current_event.get("id", "")) == target_creature_id:
		event_hint = "Current encounter: %s." % event_name
	else:
		event_hint = "Next target: %s." % event_name
	return "%s %s" % [event_hint, command_hint]

func _rewards_text(status: String) -> String:
	if status == "completed":
		return "Command Workshop unlocked. Old Tanglestack and creature events can now be repeated for more rewards."
	return "Main-path rewards include command unlocks, matching tools, and Command Workshop access after the first clear."

func _current_target_creature_id(status: String, helped: Array, required: Array) -> String:
	if status == "not_started" or status == "boss_ready" or status == "completed":
		return ""

	if not current_event.is_empty():
		return str(current_event.get("id", ""))

	for creature_id in required:
		if not helped.has(creature_id):
			return creature_id
	return ""

func _find_world_event(event_id: String) -> Dictionary:
	for event_data in world_data.get("misplaced_creatures", []):
		if str(event_data.get("id", "")) == event_id:
			return event_data.duplicate(true)
	return {}

func _build_check_card(label_text: String, is_done: bool, is_current: bool) -> UICard:
	var marker := "[Done]"
	if not is_done:
		marker = "[Now]" if is_current else "[ ]"
	var variant := "default"
	if is_done:
		variant = "done"
	elif is_current:
		variant = "current"
	var card: UICard = CARD_SCENE.instantiate()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.configure({
		"title": "%s %s" % [marker, label_text],
		"style_variant": variant,
	})
	return card

func _on_close_button_pressed() -> void:
	if _closing:
		return
	_closing = true
	ModalAnimator.animate_close($Dimmer, $Dimmer/Panel, func():
		closed.emit()
		queue_free()
	)

func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_button_pressed()
