extends Control
## MissionBoardPanel — modal panel showing available repeatable missions
## from the Mission Board NPC (Taskmaster Chip).
##
## Usage:
##   var modal := MISSION_BOARD_PANEL_SCENE.instantiate()
##   _open_modal(modal, { "module_id": "home_forest" })

signal closed
signal mission_accepted(mission_id: String)
signal mission_completed(mission_id: String)

const CARD_SCENE := preload("res://scenes/ui/card.tscn")
const UI_TEXT := preload("res://scripts/ui/ui_text.gd")

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $Dimmer/Panel
@onready var title_label: Label = $Dimmer/Panel/VBox/TitleLabel
@onready var mission_list: VBoxContainer = $Dimmer/Panel/VBox/Scroll/MissionList
@onready var close_button: Button = $Dimmer/Panel/VBox/CloseButton

var _module_id: String = ""
var _missions: Array = []
var _cooldown_timer: float = 0.0


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)


func configure(options: Dictionary) -> void:
	_module_id = str(options.get("module_id", "home_forest"))

	# Load missions from module data
	var missions_data = ModuleRegistry.get_content(_module_id, "missions")
	if missions_data is Dictionary:
		_missions = Array(missions_data.get("missions", []))
	elif missions_data is Array:
		_missions = missions_data
	else:
		_missions = []

	_build_mission_cards()
	ModalAnimator.animate_open(dimmer, panel)


func _process(delta: float) -> void:
	# Periodically refresh cooldown displays
	_cooldown_timer += delta
	if _cooldown_timer >= 1.0:
		_cooldown_timer = 0.0
		_refresh_cooldown_labels()


func _build_mission_cards() -> void:
	# Clear existing cards
	for child in mission_list.get_children():
		child.queue_free()

	for mission_data in _missions:
		var mission_id: String = str(mission_data.get("id", ""))
		if mission_id.is_empty():
			continue
		_create_mission_card(mission_id, mission_data)


func _create_mission_card(mission_id: String, mission_data: Dictionary) -> void:
	var card: UICard = CARD_SCENE.instantiate()
	mission_list.add_child(card)

	var title: String = str(mission_data.get("title", "Mission"))
	var description: String = str(mission_data.get("description", ""))
	var required_command: String = str(mission_data.get("required_command", ""))
	var target_count: int = int(mission_data.get("target_count", 1))

	# Build the body text
	var body_lines: Array[String] = []
	body_lines.append(description)

	# Required command info
	if not required_command.is_empty():
		var fantasy_name: String = ThemeManager.get_command_fantasy_name(required_command)
		body_lines.append("Command: %s (%s)" % [required_command, fantasy_name])

	# Rewards preview
	var rewards: Dictionary = mission_data.get("rewards", {})
	var xp_rewards: Dictionary = rewards.get("xp", {})
	var reward_parts: Array[String] = []
	for skill_id in xp_rewards.keys():
		reward_parts.append("+%d %s XP" % [int(xp_rewards[skill_id]), str(skill_id).capitalize()])
	var loot_table: String = str(rewards.get("loot_table", ""))
	if not loot_table.is_empty():
		reward_parts.append("+ Loot Roll")
	if not reward_parts.is_empty():
		body_lines.append("Rewards: %s" % ", ".join(reward_parts))

	# Determine mission state
	var is_active := MissionTracker.is_active(mission_id)
	var progress := MissionTracker.get_mission_progress(mission_id)
	var is_complete := bool(progress.get("complete", false))
	var on_cooldown := MissionTracker.is_on_cooldown(mission_id)

	# Progress display
	var footer := ""
	var style_variant := "default"
	var action_text := ""
	var action_disabled := false
	var action_callback: Callable

	if on_cooldown and not is_active:
		var remaining := MissionTracker.get_cooldown_remaining(mission_id)
		footer = _format_cooldown(remaining)
		style_variant = "default"
		action_text = "On Cooldown"
		action_disabled = true
		action_callback = func(): pass
	elif is_active and is_complete:
		footer = "Complete! Collect your rewards."
		style_variant = "done"
		action_text = "Complete"
		action_callback = func(): _on_complete_pressed(mission_id)
		# Show progress
		body_lines.append("Progress: %d / %d" % [int(progress.get("current", 0)), int(progress.get("target", target_count))])
	elif is_active:
		var current := int(progress.get("current", 0))
		var target := int(progress.get("target", target_count))
		footer = "In Progress: %d / %d" % [current, target]
		style_variant = "current"
		action_text = "In Progress"
		action_disabled = true
		action_callback = func(): pass
	else:
		footer = "Goal: %d encounters" % target_count
		style_variant = "default"
		action_text = "Accept"
		action_callback = func(): _on_accept_pressed(mission_id, mission_data)

	var config := {
		"title": title,
		"body": "\n".join(body_lines),
		"footer": footer,
		"style_variant": style_variant,
		"action_text": action_text,
		"action_callback": action_callback,
		"action_disabled": action_disabled,
	}

	# Add progress bar for active missions
	if is_active:
		config["progress_value"] = int(progress.get("current", 0))
		config["progress_max"] = int(progress.get("target", target_count))

	card.call_deferred("configure", config)


func _on_accept_pressed(mission_id: String, mission_data: Dictionary) -> void:
	MissionTracker.start_mission(mission_id, mission_data)
	emit_signal("mission_accepted", mission_id)
	_build_mission_cards()


func _on_complete_pressed(mission_id: String) -> void:
	MissionTracker.complete_mission(mission_id)
	emit_signal("mission_completed", mission_id)
	_build_mission_cards()


func _on_close_pressed() -> void:
	ModalAnimator.animate_close(dimmer, panel, _finish_close)


func _finish_close() -> void:
	emit_signal("closed")
	queue_free()


func _refresh_cooldown_labels() -> void:
	# Rebuild cards to update cooldown timers.
	# Only rebuild if any mission is on cooldown to avoid unnecessary work.
	var any_cooldown := false
	for mission_data in _missions:
		var mission_id: String = str(mission_data.get("id", ""))
		if MissionTracker.is_on_cooldown(mission_id):
			any_cooldown = true
			break
	if any_cooldown:
		_build_mission_cards()


func _format_cooldown(remaining_seconds: float) -> String:
	if remaining_seconds <= 0.0:
		return "Ready!"
	var minutes := int(remaining_seconds / 60.0)
	var seconds := int(remaining_seconds) % 60
	if minutes > 0:
		return "On Cooldown: %dm %ds" % [minutes, seconds]
	return "On Cooldown: %ds" % seconds
