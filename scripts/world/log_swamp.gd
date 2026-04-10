extends Node2D

signal return_to_menu_requested
signal zone_gate_requested(zone_id: String)

const GUIDE_TERMINAL_PATH := "res://scenes/ui/guide_terminal.tscn"
const EVENT_TERMINAL_PATH := "res://scenes/ui/event_micro_terminal.tscn"
const DIALOGUE_PANEL_PATH := "res://scenes/ui/dialogue_panel.tscn"
const INVENTORY_PANEL_PATH := "res://scenes/ui/inventory_panel.tscn"
const SKILLS_PANEL_PATH := "res://scenes/ui/skills_panel.tscn"
const COMMAND_WORKSHOP_PANEL_PATH := "res://scenes/ui/command_workshop_panel.tscn"
const QUEST_PANEL_PATH := "res://scenes/ui/quest_panel.tscn"
const MISSION_BOARD_PANEL_PATH := "res://scenes/ui/mission_board_panel.tscn"
const EXPEDITION_SELECT_PATH := "res://scenes/ui/expedition_select_panel.tscn"
const WANDER_ENCOUNTER_PATH := "res://scenes/ui/wander_encounter_panel.tscn"
const UI_TEXT := preload("res://scripts/ui/ui_text.gd")
const QuestChainManagerScript := preload("res://scripts/systems/quest_chain_manager.gd")

## Creature textures for the swamp zone — frogs and birds from the animal pack.
const EVENT_TEXTURES := {
	"frog": preload("res://assets/animals/FreeAnimalPack/FrogIdle.png"),
	"bird": preload("res://assets/animals/FreeAnimalPack/BirdFly.png"),
}

const INTERACTION_RANGE := 110.0

## Module ID for content loading.
const MODULE_ID := "log_swamp"

## XP amounts awarded by encounters in this zone.
const CREATURE_XP_MIN := 20
const CREATURE_XP_MAX := 30
const BOSS_XP_AMOUNT := 60
const COMMAND_LEARN_XP := 15

@onready var player: CharacterBody2D = $Player
@onready var region_label: Label = $HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/RegionLabel
@onready var path_label: Label = $HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/PathLabel
@onready var compact_status_label: Label = $HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/CompactStatusLabel
@onready var body_row: HBoxContainer = $HUDLayer/HUDMargin/HUDVBox/BodyRow
@onready var quest_label: Label = $HUDLayer/HUDMargin/HUDVBox/BodyRow/QuestPanel/QuestBox/QuestLabel
@onready var info_label: Label = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/InfoPanel/InfoBox/InfoLabel
@onready var stats_label: Label = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/StatsPanel/StatsBox/StatsLabel
@onready var parent_helper: PanelContainer = $HUDLayer/HUDMargin/HUDVBox/BodyRow/RightColumn/ParentHelperPanel
@onready var modal_layer: Control = $HUDLayer/ModalLayer
var event_sprite: Sprite2D  # May be null — tilemap handles creature visuals now
@onready var event_name_label: Label = $Hotspots/CreatureHotspot/NameLabel
@onready var toggle_panels_button: Button = $HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/TogglePanelsButton
@onready var guide_terminal_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/GuideTerminalButton
@onready var creature_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/CreatureButton
@onready var boss_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/BossButton
@onready var workshop_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/WorkshopButton
@onready var quest_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/QuestButton
@onready var mission_board_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/MissionBoardButton
@onready var expedition_button: Button = $HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/ExpeditionButton

var quest_data: Dictionary = {}
var world_data: Dictionary = {}
var dialogue_data: Dictionary = {}
var current_event: Dictionary = {}
var pending_interaction_id := ""
var panels_expanded := false
var hotspot_map: Dictionary = {}
var hotspot_titles: Dictionary = {
	"swamp_guide": "Murk the Log Keeper",
	"guide_terminal": "the Guide Terminal",
	"creature_event": "a swamp creature",
	"boss": "the Bog Warden",
	"syslog_marsh": "the Syslog Marsh cabin",
	"daemon_den": "the Daemon Den cabin",
	"cron_cave": "the Cron Cave cabin",
	"audit_trail": "the Audit Trail cabin",
	"mail_pool": "the Mail Pool cabin",
	"home_gate": "/home (Forest)",
	"etc_gate": "/etc (Castle)"
}
var folder_house_paths: Dictionary = {
	"syslog_marsh": "pond",
	"daemon_den": "marsh",
	"cron_cave": "news",
	"audit_trail": "patrol",
	"mail_pool": "archive"
}
var rng := RandomNumberGenerator.new()
var quest_chain_manager: RefCounted = null
var hotspot_manager: HotspotManager = null
var _wander_encounter_data: Dictionary = {}
var _wander_hotspot_id: String = ""
var _hotspot_refresh_timer: Timer = null


func _ready() -> void:
	rng.randomize()
	# Paint tilemap background behind all existing nodes
	ZoneTilemapPainter.setup_zone_background(self, "swamp")
	# Hide legacy flat-color polygons and paths
	_hide_legacy_backgrounds()
	player.set_camera_limits(0, 0, 30 * 64, 18 * 64)
	ThemeManager.apply_to($HUDLayer/HUDMargin)
	ThemeManager.apply_to($HUDLayer/ModalLayer)
	LinuxSim.ensure_profile_filesystem()

	# Load content from the log_swamp module.
	var module_quest_data: Variant = ModuleRegistry.get_content(MODULE_ID, "quests")
	if module_quest_data is Dictionary:
		quest_data = module_quest_data.duplicate(true)

	var module_world_data: Variant = ModuleRegistry.get_content(MODULE_ID, "world")
	if module_world_data is Dictionary:
		world_data = module_world_data.duplicate(true)

	var module_dialogue: Variant = ModuleRegistry.get_content(MODULE_ID, "dialogue")
	if module_dialogue is Dictionary:
		dialogue_data = module_dialogue.duplicate(true)

	# Quest Chain Manager setup
	if quest_data.has("quests"):
		quest_chain_manager = QuestChainManagerScript.new()
		quest_chain_manager.load_chain(quest_data)
		quest_chain_manager.quest_started.connect(_on_chain_quest_started)
		quest_chain_manager.quest_completed.connect(_on_chain_quest_completed)
		quest_chain_manager.chain_completed.connect(_on_chain_completed)
		quest_chain_manager.objective_progressed.connect(_on_chain_objective_progressed)

	# Wander & Discover: Hotspot Manager setup
	var encounters_data: Variant = ModuleRegistry.get_content(MODULE_ID, "encounters")
	var creatures_data: Variant = ModuleRegistry.get_content(MODULE_ID, "creatures")
	hotspot_manager = HotspotManager.new()
	hotspot_manager.setup(
		world_data if world_data is Dictionary else {},
		encounters_data if encounters_data is Dictionary else {},
		creatures_data if creatures_data is Dictionary else {}
	)
	hotspot_manager.refresh_all_expired()
	_update_wander_encounter()

	# Periodic refresh timer (every 60 seconds).
	_hotspot_refresh_timer = Timer.new()
	_hotspot_refresh_timer.wait_time = 60.0
	_hotspot_refresh_timer.autostart = true
	_hotspot_refresh_timer.timeout.connect(_on_hotspot_refresh_timer)
	add_child(_hotspot_refresh_timer)

	hotspot_map = {
		"swamp_guide": $Hotspots/SwampGuideHotspot,
		"guide_terminal": $Hotspots/GuideTerminalHotspot,
		"creature_event": $Hotspots/CreatureHotspot,
		"boss": $Hotspots/BossHotspot,
		"syslog_marsh": $Hotspots/SyslogMarshHotspot,
		"daemon_den": $Hotspots/DaemonDenHotspot,
		"cron_cave": $Hotspots/CronCaveHotspot,
		"audit_trail": $Hotspots/AuditTrailHotspot,
		"mail_pool": $Hotspots/MailPoolHotspot,
		"home_gate": $Hotspots/HomeGateHotspot,
		"etc_gate": $Hotspots/EtcGateHotspot
	}

	for hotspot_id: String in hotspot_map.keys():
		var area: Area2D = hotspot_map[hotspot_id]
		area.input_event.connect(_on_hotspot_input.bind(hotspot_id))

	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/TalkButton.pressed.connect(_on_talk_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/GuideTerminalButton.pressed.connect(_on_guide_terminal_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/CreatureButton.pressed.connect(_on_creature_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/BossButton.pressed.connect(_on_boss_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/WorkshopButton.pressed.connect(_on_workshop_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/QuestButton.pressed.connect(_on_quest_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/MissionBoardButton.pressed.connect(_on_mission_board_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/ExpeditionButton.pressed.connect(_on_expedition_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/InventoryButton.pressed.connect(_on_inventory_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/SkillsButton.pressed.connect(_on_skills_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/SaveButton.pressed.connect(_on_save_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/ParentHelperButton.pressed.connect(_on_parent_helper_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/MenuButton.pressed.connect(_on_menu_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/TogglePanelsButton.pressed.connect(_on_toggle_panels_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/QuestsMiniButton.pressed.connect(_on_quest_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/InventoryMiniButton.pressed.connect(_on_inventory_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/SkillsMiniButton.pressed.connect(_on_skills_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/SaveMiniButton.pressed.connect(_on_save_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow/MenuMiniButton.pressed.connect(_on_menu_button_pressed)

	player.move_finished.connect(_on_player_move_finished)
	GameState.profile_changed.connect(_refresh_hud)
	parent_helper.visible = false
	_apply_player_appearance()
	_pick_current_event()
	_apply_hud_mode()
	_refresh_hud()
	call_deferred("_maybe_show_arrival_intro")


func _apply_player_appearance() -> void:
	player.call("apply_fur_color", str(GameState.profile.get("fur_color", "gold")))


func _refresh_hud() -> void:
	# Region label with progressive reveal: show real path once any reading/investigation skill >= 5
	var region_text := "The Log Swamp"
	var max_skill: int = maxi(
		GameState.get_skill_level("reading"),
		GameState.get_skill_level("investigation")
	)
	if max_skill >= 5:
		region_text += "  (/var/log)"
	region_label.text = region_text

	path_label.text = "Current path: %s" % GameState.get_current_directory()
	quest_label.text = _build_quest_text()

	# Stats display with swamp-relevant skills.
	var stage: String = GameState.get_growth_stage().replace("_", " ").capitalize()
	stats_label.text = "Growth: %s (Total Lv %d)\nReading %d | Investigation %d\nCommands: %s" % [
		stage,
		GameState.get_total_level(),
		GameState.get_skill_level("reading"),
		GameState.get_skill_level("investigation"),
		", ".join(_command_labels())
	]
	if info_label.text.is_empty():
		_set_info_text("Click the swamp to walk. Click a creature or terminal when you are close enough to interact.")
	_refresh_action_buttons()
	_configure_parent_helper()
	_update_event_art()
	_apply_hud_mode()


func _apply_hud_mode() -> void:
	body_row.visible = panels_expanded
	toggle_panels_button.text = "Hide Panels" if panels_expanded else "Show Panels"


func _set_info_text(message: String) -> void:
	info_label.text = message
	compact_status_label.text = message


func _command_labels() -> Array[String]:
	var labels: Array[String] = []
	for command_id: Variant in GameState.profile.get("unlocked_commands", []):
		labels.append(str(command_id))
	return labels


func _refresh_action_buttons() -> void:
	guide_terminal_button.disabled = not GameState.has_flag("met_swamp_guide")
	guide_terminal_button.text = "Open Guide Terminal" if not guide_terminal_button.disabled else "Guide Terminal Locked"

	creature_button.disabled = not _can_open_creature_event()
	creature_button.text = "Help Current Creature"

	boss_button.disabled = not _can_face_boss()
	boss_button.text = "Face Bog Warden" if not boss_button.disabled else "Boss Locked"

	workshop_button.disabled = not GameState.has_flag("swamp_workshop_unlocked")
	workshop_button.text = "Open Command Workshop" if not workshop_button.disabled else "Command Workshop Locked"

	mission_board_button.disabled = not GameState.has_flag("met_swamp_guide")
	mission_board_button.text = "Mission Board" if not mission_board_button.disabled else "Mission Board Locked"

	expedition_button.disabled = not GameState.has_flag("met_swamp_guide")
	expedition_button.text = "Expeditions" if not expedition_button.disabled else "Expeditions Locked"

	quest_button.disabled = false
	quest_button.text = "Open Quest Journal"


func _configure_parent_helper() -> void:
	var tips: Array = []
	tips.append("Zone: The Log Swamp (/var/log)")
	tips.append("Skills: reading, investigation")
	tips.append("Commands: cat, head, tail, less, wc, grep, sort, diff, uniq")
	if not current_event.is_empty():
		tips.append("Current creature: %s needs %s." % [
			str(current_event.get("name", current_event.get("creature_name", "Creature"))),
			UI_TEXT.command(str(current_event.get("required_command", "cat")))
		])
	parent_helper.call("configure", GameState.get_current_directory(), GameState.profile.get("unlocked_commands", []), tips)


func _build_quest_text() -> String:
	var lines: Array[String] = ["Explore The Log Swamp and learn to read log files."]

	# Chain quest progress
	lines.append_array(_build_chain_quest_lines())

	if not current_event.is_empty() and _can_open_creature_event():
		lines.append("Current encounter: %s wants help with %s." % [
			str(current_event.get("name", current_event.get("creature_name", "Creature"))),
			UI_TEXT.command(str(current_event.get("required_command", "cat")))
		])

	return "\n".join(lines)


func _pick_current_event() -> void:
	# Use wander encounter from hotspot manager if available.
	_update_wander_encounter()
	if not _wander_encounter_data.is_empty():
		current_event = _wander_encounter_data.duplicate(true)
		if not current_event.has("name") and current_event.has("creature_name"):
			current_event["name"] = current_event["creature_name"]
		_update_event_art()
		return
	current_event = {}
	_update_event_art()


func _update_event_art() -> void:
	if current_event.is_empty():
		event_name_label.text = ""
		return
	var display_name: String = str(current_event.get("name", current_event.get("creature_name", "Creature")))
	var creature_id: String = str(current_event.get("creature_id", current_event.get("id", "frog")))
	# Map creature types to available textures.
	var tex_key := "frog"
	if creature_id in ["heron", "dragonfly"]:
		tex_key = "bird"
	if event_sprite != null:
		event_sprite.texture = EVENT_TEXTURES.get(tex_key, EVENT_TEXTURES["frog"])
	event_name_label.text = "%s\nNeeds %s" % [display_name, str(current_event.get("required_command", "cat"))]


func _maybe_show_arrival_intro() -> void:
	if GameState.has_flag("seen_swamp_arrival_intro"):
		return
	_show_dialogue("swamp_sage_default", "Welcome to the Swamp")


func _show_dialogue(dialogue_key: String, title: String = "Story") -> void:
	var lines: Array = dialogue_data.get(dialogue_key, [])
	if lines.is_empty():
		return
	var modal: Control = load(DIALOGUE_PANEL_PATH).instantiate()
	_open_modal(modal, {
		"context_id": dialogue_key,
		"title": title,
		"lines": lines
	})


func _open_modal(modal: Control, options: Dictionary = {}) -> void:
	modal_layer.add_child(modal)
	if modal.has_method("configure"):
		modal.call_deferred("configure", options)
	if modal.has_signal("completed"):
		modal.completed.connect(_on_dialogue_completed)
	if modal.has_signal("event_resolved"):
		modal.event_resolved.connect(_on_event_resolved)
	if modal.has_signal("boss_cleared"):
		modal.boss_cleared.connect(_on_boss_cleared)
	if modal.has_signal("closed"):
		modal.closed.connect(_on_modal_closed)
	if modal.has_signal("encounter_resolved"):
		modal.encounter_resolved.connect(_on_wander_encounter_resolved)
	if modal.has_signal("command_success"):
		modal.command_success.connect(_on_terminal_command_success)
	if modal.has_signal("command_executed"):
		modal.command_executed.connect(_on_encounter_command_executed)


func _request_interaction(hotspot_id: String) -> void:
	if modal_layer.get_child_count() > 0:
		return

	var hotspot: Variant = hotspot_map.get(hotspot_id)
	if hotspot == null:
		return

	var area: Area2D = hotspot as Area2D
	if player.global_position.distance_to(area.global_position) <= INTERACTION_RANGE:
		pending_interaction_id = ""
		_trigger_interaction(hotspot_id)
	else:
		pending_interaction_id = hotspot_id
		_set_info_text("Walk closer to %s." % str(hotspot_titles.get(hotspot_id, "that spot")))
		player.move_to(_approach_point(area.global_position))


func _approach_point(target_position: Vector2) -> Vector2:
	var direction: Vector2 = (player.global_position - target_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.DOWN
	return target_position + direction * 74.0


func _trigger_interaction(hotspot_id: String) -> void:
	match hotspot_id:
		"swamp_guide":
			_on_talk_button_pressed()
		"guide_terminal":
			_on_guide_terminal_button_pressed()
		"creature_event":
			_on_creature_button_pressed()
		"boss":
			_on_boss_button_pressed()
		"syslog_marsh", "daemon_den", "cron_cave", "audit_trail", "mail_pool":
			_open_folder_house_terminal(hotspot_id)
		"home_gate":
			_set_info_text("Returning to the Home Folder Forest...")
			emit_signal("zone_gate_requested", "home_forest")
		"etc_gate":
			_set_info_text("The stone path rises toward Config Castle...")
			emit_signal("zone_gate_requested", "config_castle")


func _on_hotspot_input(_viewport: Node, event: InputEvent, _shape_idx: int, hotspot_id: String) -> void:
	if not _is_press_event(event):
		return
	get_viewport().set_input_as_handled()
	_request_interaction(hotspot_id)


func _unhandled_input(event: InputEvent) -> void:
	if modal_layer.get_child_count() > 0:
		return
	if not _is_press_event(event):
		return
	pending_interaction_id = ""
	player.move_to(get_global_mouse_position())
	_set_info_text("The puppy squelches through The Log Swamp.")


func _is_press_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if event is InputEventScreenTouch:
		return event.pressed
	return false


func _on_player_move_finished() -> void:
	if pending_interaction_id.is_empty():
		return
	var target_id: String = pending_interaction_id
	pending_interaction_id = ""
	_request_interaction(target_id)


func _on_talk_button_pressed() -> void:
	var dialogue_key := "swamp_sage_default"
	if not GameState.has_flag("met_swamp_guide"):
		dialogue_key = "swamp_sage_default"
	_set_info_text("Murk the Log Keeper clears his throat and croaks wisely.")
	_show_dialogue(dialogue_key, "Murk the Log Keeper")


func _on_guide_terminal_button_pressed() -> void:
	if not GameState.has_flag("met_swamp_guide"):
		_set_info_text("Meet Murk the Log Keeper before using the guide terminal.")
		return
	_set_info_text("The guide terminal glows green, ready to translate swamp commands.")
	var modal: Control = load(GUIDE_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"cwd": GameState.get_current_directory(),
		"title": "Swamp Guide Terminal",
		"helper_text": "Tap a command icon or type the real command. The path shown here is the same path the game world is using."
	})


func _on_creature_button_pressed() -> void:
	if not GameState.has_flag("met_swamp_guide"):
		_set_info_text("Talk to Murk the Log Keeper first to begin your swamp training.")
		return
	if not _can_open_creature_event():
		_set_info_text("No guided creature task is ready yet.")
		return
	if current_event.is_empty():
		_pick_current_event()
	if current_event.is_empty():
		_set_info_text("No creature event is ready right now.")
		return
	# If a wander encounter is active, open the WanderEncounterPanel.
	if not _wander_encounter_data.is_empty() and not _wander_hotspot_id.is_empty():
		var wander_name: String = str(_wander_encounter_data.get("creature_name", "A creature"))
		_set_info_text("%s needs help! Use %s." % [
			wander_name,
			UI_TEXT.command(str(_wander_encounter_data.get("required_command", "cat")))
		])
		var wander_modal: Control = load(WANDER_ENCOUNTER_PATH).instantiate()
		_open_modal(wander_modal, {
			"encounter_data": _wander_encounter_data
		})
		return

	_set_info_text("%s needs help with %s." % [
		str(current_event.get("name", "A creature")),
		UI_TEXT.command(str(current_event.get("required_command", "cat")))
	])
	var modal: Control = load(EVENT_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"event": current_event
	})


func _on_boss_button_pressed() -> void:
	if not _can_face_boss():
		_set_info_text("The Bog Warden lurks in the deep swamp. Complete more quests to face it.")
		return
	_set_info_text("The Bog Warden rises from the murky depths, blocking the Deep Bog entrance.")
	# Use a generic encounter panel for the boss since there is no swamp-specific boss scene yet.
	var modal: Control = load(EVENT_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"event": {
			"id": "bog_warden",
			"name": "Bog Warden",
			"required_command": "grep",
			"terminal_cwd": "/var/log",
			"description": "The Bog Warden guards the deepest part of the swamp. Use your investigation skills to find its weakness!"
		}
	})


func _on_workshop_button_pressed() -> void:
	if not GameState.has_flag("swamp_workshop_unlocked"):
		_set_info_text("The Command Workshop unlocks after completing the swamp quest chain.")
		return
	_set_info_text("Murk opens the Command Workshop. Improve your reading and investigation tools here.")
	var modal: Control = load(COMMAND_WORKSHOP_PANEL_PATH).instantiate()
	_open_modal(modal, {})


func _on_mission_board_button_pressed() -> void:
	if not GameState.has_flag("met_swamp_guide"):
		_set_info_text("Meet Murk the Log Keeper before visiting the Mission Board.")
		return
	_set_info_text("Lily the Librarian opens the Mission Board. Pick a repeatable task for bonus XP and loot.")
	var modal: Control = load(MISSION_BOARD_PANEL_PATH).instantiate()
	_open_modal(modal, { "module_id": MODULE_ID })
	if modal.has_signal("mission_accepted"):
		modal.mission_accepted.connect(_on_mission_accepted)
	if modal.has_signal("mission_completed"):
		modal.mission_completed.connect(_on_mission_completed)


func _on_mission_accepted(mission_id: String) -> void:
	_set_info_text("Mission accepted: %s. Complete creature encounters to make progress." % mission_id.replace("_", " ").capitalize())
	_refresh_hud()


func _on_mission_completed(mission_id: String) -> void:
	_set_info_text("Mission complete! Rewards collected for %s." % mission_id.replace("_", " ").capitalize())
	_refresh_hud()


func _on_expedition_button_pressed() -> void:
	if not GameState.has_flag("met_swamp_guide"):
		_set_info_text("Talk to Murk the Log Keeper first before heading on expeditions.")
		return
	_set_info_text("Choose an expedition to explore deeper into the swamp.")
	var encounters_data: Variant = ModuleRegistry.get_content(MODULE_ID, "encounters")
	var modal: Control = load(EXPEDITION_SELECT_PATH).instantiate()
	_open_modal(modal, {
		"module_id": MODULE_ID,
		"encounters_data": encounters_data
	})
	if modal.has_signal("expedition_completed"):
		modal.expedition_completed.connect(_on_expedition_completed)


func _on_expedition_completed(_expedition_id: String) -> void:
	_set_info_text("Expedition complete! Your pack is heavier with swamp treasures.")
	_refresh_hud()


func _on_quest_button_pressed() -> void:
	_set_info_text("The quest journal opens with the current task, progress, and next step.")
	var modal: Control = load(QUEST_PANEL_PATH).instantiate()
	_open_modal(modal, {
		"current_event": current_event
	})


func _open_folder_house_terminal(folder_id: String) -> void:
	var folder_name: String = str(folder_house_paths.get(folder_id, ""))
	if folder_name.is_empty():
		return

	var target_path := "/var/log/%s" % folder_name
	_set_info_text("%s opens onto the path %s." % [str(hotspot_titles.get(folder_id, "Cabin")), target_path])

	var modal: Control = load(GUIDE_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"cwd": target_path,
		"title": "%s" % str(hotspot_titles.get(folder_id, "Cabin")),
		"helper_text": "This cabin matches the log directory %s. Tap an icon or type a learned command to explore it." % target_path
	})


func _on_save_button_pressed() -> void:
	GameState.save()
	_set_info_text("Progress saved. Browser builds will store this in the local save path.")


func _on_inventory_button_pressed() -> void:
	_set_info_text("The puppy checks the pack for swamp supplies.")
	var modal: Control = load(INVENTORY_PANEL_PATH).instantiate()
	_open_modal(modal, {})


func _on_skills_button_pressed() -> void:
	_set_info_text("The skill journal opens so you can check current levels.")
	var modal: Control = load(SKILLS_PANEL_PATH).instantiate()
	_open_modal(modal, {})


func _on_parent_helper_button_pressed() -> void:
	parent_helper.visible = not parent_helper.visible
	_set_info_text("Parent Helper %s." % ("opened" if parent_helper.visible else "hidden"))


func _on_toggle_panels_button_pressed() -> void:
	panels_expanded = not panels_expanded
	_apply_hud_mode()


func _on_menu_button_pressed() -> void:
	emit_signal("return_to_menu_requested")


func _on_dialogue_completed(context_id: String) -> void:
	match context_id:
		"swamp_sage_default":
			if not GameState.has_flag("seen_swamp_arrival_intro"):
				GameState.set_flag("seen_swamp_arrival_intro", true)
			if not GameState.has_flag("met_swamp_guide"):
				GameState.set_flag("met_swamp_guide", true)
				# Unlock the first reading command: cat
				if GameState.unlock_command("cat"):
					_set_info_text("Murk teaches a new command: %s -- the Scroll Reader!" % UI_TEXT.command("cat"))
					var skill_for_cat: String = ThemeManager.get_command_skill("cat")
					if not skill_for_cat.is_empty():
						GameState.award_xp(skill_for_cat, COMMAND_LEARN_XP)
				_set_info_text("Click the swamp to explore. The Guide Terminal is now active.")
		_:
			pass
	_refresh_hud()


func _on_event_resolved(event_id: String) -> void:
	# Award XP for the creature encounter based on the required command's skill.
	var resolved_event: Dictionary = current_event
	if resolved_event.is_empty():
		resolved_event = {}
	var required_command: String = str(resolved_event.get("required_command", ""))
	if not required_command.is_empty():
		var skill_id: String = ThemeManager.get_command_skill(required_command)
		if not skill_id.is_empty():
			var xp_amount: int = rng.randi_range(CREATURE_XP_MIN, CREATURE_XP_MAX)
			GameState.award_xp(skill_id, xp_amount)

	# Roll loot from the creature encounter's loot table if present.
	var loot_table_id: String = str(resolved_event.get("loot_table", "swamp_common"))
	if LootSystem.has_table(loot_table_id):
		var loot: Array = LootSystem.roll_loot(loot_table_id, GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	# Quest chain progress
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	# Mission board progress
	if not required_command.is_empty():
		var progressed: Array = MissionTracker.check_encounter_progress(required_command)
		for mid: Variant in progressed:
			if MissionTracker.is_mission_complete(mid):
				_set_info_text("Mission ready to turn in! Visit the Mission Board to collect rewards.")

	_set_info_text("The swamp settles as another creature gets the help it needs.")
	_pick_current_event()
	_refresh_hud()


func _on_boss_cleared(_boss_id: String) -> void:
	# Award boss XP to investigation skill.
	GameState.award_xp("investigation", BOSS_XP_AMOUNT)
	GameState.record_boss_kill("bog_warden")

	# Roll boss loot table.
	if LootSystem.has_table("swamp_boss"):
		var loot: Array = LootSystem.roll_loot("swamp_boss", GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	GameState.set_flag("swamp_workshop_unlocked", true)
	_set_info_text("The Bog Warden retreats into the Deep Bog. The swamp is safer now.")
	_pick_current_event()
	_refresh_hud()


func _on_modal_closed() -> void:
	_refresh_hud()


# -- Quest Chain Manager handlers --

func _notify_chain_command_use(command_name: String) -> void:
	if quest_chain_manager == null:
		return
	quest_chain_manager.record_command_use(command_name)
	var status: Dictionary = quest_chain_manager.check_quest_completion()
	if bool(status.get("complete", false)):
		var quest_id: String = str(status.get("quest_id", ""))
		var quest_data_entry: Dictionary = quest_chain_manager.get_quest_by_id(quest_id)
		var rewards: Dictionary = quest_chain_manager.complete_current_quest()
		# Show completion dialogue.
		var dialogue_key: String = str(quest_data_entry.get("dialogue_complete", ""))
		if not dialogue_key.is_empty():
			_show_dialogue(dialogue_key, "Quest Complete: %s" % str(quest_data_entry.get("title", "Quest")))
		# Show loot feedback for item rewards.
		var items: Array = rewards.get("items", [])
		if not items.is_empty():
			FeedbackManager.show_loot_drop(items)
		# If there is a next quest, start it and show its start dialogue.
		var next_quest_id: String = str(rewards.get("next_quest", ""))
		if not next_quest_id.is_empty() and next_quest_id != "null":
			var next_quest: Dictionary = quest_chain_manager.start_next_quest()
			if not next_quest.is_empty():
				var start_dialogue: String = str(next_quest.get("dialogue_start", ""))
				if not start_dialogue.is_empty():
					call_deferred("_show_dialogue", start_dialogue, "New Quest: %s" % str(next_quest.get("title", "Quest")))
		_set_info_text("Quest complete! %s" % str(quest_data_entry.get("title", "")))
		_refresh_hud()


func _on_chain_quest_started(quest_id: String) -> void:
	_set_info_text("New quest started: %s" % str(quest_chain_manager.get_quest_by_id(quest_id).get("title", quest_id)))
	_refresh_hud()


func _on_chain_quest_completed(_quest_id: String, _rewards: Dictionary) -> void:
	_refresh_hud()


func _on_chain_completed() -> void:
	_show_dialogue("quest_swamp_intro_10_complete", "Swamp Quest Chain Complete!")
	_set_info_text("You have completed the entire Log Swamp quest chain! The Swamp Sage is proud.")
	GameState.set_flag("swamp_workshop_unlocked", true)
	_refresh_hud()


func _on_chain_objective_progressed(_quest_id: String, _objective_index: int, _current: int, _required: int) -> void:
	_refresh_hud()


func _on_terminal_command_success(result: Dictionary) -> void:
	var command_name: String = str(result.get("command", ""))
	if not command_name.is_empty():
		_notify_chain_command_use(command_name)


func _on_encounter_command_executed(command: String, success: bool) -> void:
	if success and not command.is_empty():
		_notify_chain_command_use(command)


func _build_chain_quest_lines() -> Array[String]:
	var chain_lines: Array[String] = []
	if quest_chain_manager == null:
		return chain_lines

	if quest_chain_manager.is_chain_complete():
		chain_lines.append("--- Swamp Sage's Lessons: All Complete! ---")
		return chain_lines

	var current: Dictionary = quest_chain_manager.get_current_quest()
	if current.is_empty():
		return chain_lines

	var progress: Dictionary = quest_chain_manager.get_chain_progress()
	chain_lines.append("--- Swamp Sage's Lessons (%d/%d) ---" % [int(progress.get("current_index", 0)) + 1, int(progress.get("total", 0))])
	chain_lines.append(str(current.get("title", "Quest")))

	var quest_id: String = str(current.get("id", ""))
	var objectives: Array = current.get("objectives", [])
	var stored: Variant = GameState.profile.get("quests", {}).get(quest_id, {})
	var stored_objs: Array = []
	if stored is Dictionary:
		stored_objs = stored.get("objectives", [])

	for i: int in objectives.size():
		var obj: Dictionary = objectives[i]
		var cur := 0
		var req: int = int(obj.get("count", 1))
		if i < stored_objs.size() and stored_objs[i] is Dictionary:
			cur = int(stored_objs[i].get("current", 0))
			req = int(stored_objs[i].get("required", req))
		var marker: String = "[Done]" if cur >= req else "[ ]"
		chain_lines.append("%s %s (%d/%d)" % [marker, str(obj.get("description", "")), cur, req])

	return chain_lines


func _can_open_creature_event() -> bool:
	if not GameState.has_flag("met_swamp_guide"):
		return false
	return true


func _can_face_boss() -> bool:
	if not GameState.has_flag("met_swamp_guide"):
		return false
	# Boss unlocks when the quest chain is complete or nearly complete.
	if quest_chain_manager != null and quest_chain_manager.is_chain_complete():
		return true
	# Also allow if the boss was already defeated.
	var boss_kills: Variant = GameState.profile.get("boss_kills", {})
	if boss_kills is Dictionary and boss_kills.has("bog_warden"):
		return true
	return false


func _hide_legacy_backgrounds() -> void:
	for node_name: String in ["SwampFloor", "SwampBog", "MuddyStream", "Boardwalk", "SidePath"]:
		var node: Node = get_node_or_null(node_name)
		if node != null:
			node.visible = false


# -- Wander & Discover --

func _update_wander_encounter() -> void:
	_wander_encounter_data = {}
	_wander_hotspot_id = ""
	if hotspot_manager == null:
		return
	var active: Dictionary = hotspot_manager.get_active_hotspot_encounters()
	if active.is_empty():
		return
	for hid: String in active.keys():
		_wander_hotspot_id = hid
		_wander_encounter_data = active[hid]
		break


func _on_hotspot_refresh_timer() -> void:
	if hotspot_manager == null:
		return
	var refreshed: Array = hotspot_manager.refresh_all_expired()
	if not refreshed.is_empty():
		_update_wander_encounter()
		_pick_current_event()
		_refresh_hud()


func _on_wander_encounter_resolved(_encounter_id: String) -> void:
	if hotspot_manager != null and not _wander_hotspot_id.is_empty():
		hotspot_manager.mark_completed(_wander_hotspot_id)

	var required_command: String = str(_wander_encounter_data.get("required_command", ""))
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	_wander_encounter_data = {}
	_wander_hotspot_id = ""
	_update_wander_encounter()

	_set_info_text("The swamp settles as another creature finds its way.")
	_pick_current_event()
	_refresh_hud()
