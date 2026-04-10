extends Node2D

signal return_to_menu_requested
signal zone_gate_requested(zone_id: String)

const GUIDE_TERMINAL_PATH := "res://scenes/ui/guide_terminal.tscn"
const EVENT_TERMINAL_PATH := "res://scenes/ui/event_micro_terminal.tscn"
const OLD_TANGLESTACK_PATH := "res://scenes/encounters/old_tanglestack_panel.tscn"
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

## Creature textures for castle zone encounters.
const EVENT_TEXTURES := {
	"gate_guardian": preload("res://assets/animals/FreeAnimalPack/PigIdle.png"),
	"key_keeper": preload("res://assets/animals/FreeAnimalPack/JumpCattt.png"),
	"pipe_sprite": preload("res://assets/animals/FreeAnimalPack/BirdFly.png"),
	"scroll_golem": preload("res://assets/animals/FreeAnimalPack/FrogIdle.png"),
	"shadow_knight": preload("res://assets/animals/FreeAnimalPack/PigIdle.png"),
}
const DEFAULT_CREATURE_TEXTURE := preload("res://assets/animals/FreeAnimalPack/JumpCattt.png")

const INTERACTION_RANGE := 110.0

const MODULE_ID := "config_castle"

## XP amounts awarded by encounters.
const CREATURE_XP_MIN := 15
const CREATURE_XP_MAX := 25
const BOSS_XP_AMOUNT := 50
const COMMAND_LEARN_XP := 10

## Castle-specific quest ID for the main story arc.
const CASTLE_QUEST_ID := "castle_intro"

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
	"steward": "the Castle Steward",
	"pipe_master": "the Pipe Master",
	"guide_terminal": "the Guide Terminal",
	"creature_event": "the castle creature",
	"boss": "the Stone Gargoyle King",
	"castle_gate": "the Castle Gate",
	"throne_room": "the Throne Room",
	"library": "the Royal Library",
	"dungeon": "the Dungeon",
	"pipe_works": "the Pipe Works",
	"home_gate": "/home (Forest)",
	"var_gate": "/var (Swamp)",
}
var folder_house_paths: Dictionary = {
	"castle_gate": "castle_gate",
	"throne_room": "throne_room",
	"library": "library",
	"dungeon": "dungeon",
	"pipe_works": "pipe_works",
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
	ZoneTilemapPainter.setup_zone_background(self, "castle")
	# Hide legacy flat-color polygons and paths
	_hide_legacy_backgrounds()
	player.set_camera_limits(0, 0, 30 * 64, 18 * 64)
	ThemeManager.apply_to($HUDLayer/HUDMargin)
	ThemeManager.apply_to($HUDLayer/ModalLayer)
	LinuxSim.ensure_profile_filesystem()

	# Load content from config_castle module.
	var cc_quest_data: Variant = ModuleRegistry.get_content(MODULE_ID, "quests")
	if cc_quest_data is Dictionary:
		quest_data = cc_quest_data.duplicate(true)

	var cc_world: Variant = ModuleRegistry.get_content(MODULE_ID, "world")
	if cc_world is Dictionary:
		world_data = cc_world.duplicate(true)

	var cc_dialogue: Variant = ModuleRegistry.get_content(MODULE_ID, "dialogue")
	if cc_dialogue is Dictionary:
		dialogue_data = cc_dialogue.duplicate(true)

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
		"steward": $Hotspots/StewardHotspot,
		"pipe_master": $Hotspots/PipeMasterHotspot,
		"guide_terminal": $Hotspots/GuideTerminalHotspot,
		"creature_event": $Hotspots/CreatureHotspot,
		"boss": $Hotspots/BossHotspot,
		"castle_gate": $Hotspots/CastleGateHotspot,
		"throne_room": $Hotspots/ThroneRoomHotspot,
		"library": $Hotspots/LibraryHotspot,
		"dungeon": $Hotspots/DungeonHotspot,
		"pipe_works": $Hotspots/PipeWorksHotspot,
		"home_gate": $Hotspots/HomeGateHotspot,
		"var_gate": $Hotspots/VarGateHotspot,
	}

	for hotspot_id: String in hotspot_map.keys():
		var area: Area2D = hotspot_map[hotspot_id]
		area.input_event.connect(_on_hotspot_input.bind(hotspot_id))

	# Connect action buttons
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/TalkButton.pressed.connect(_on_steward_button_pressed)
	$HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox/PipeMasterButton.pressed.connect(_on_pipe_master_button_pressed)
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
	# Region label with progressive reveal: show real path once any skill >= 10
	var region_text := "Config Castle"
	var max_skill: int = maxi(
		GameState.get_skill_level("permissions"),
		GameState.get_skill_level("plumbing")
	)
	if max_skill >= 10:
		region_text += "  (/etc)"
	region_label.text = region_text

	path_label.text = "Current path: %s" % GameState.get_current_directory()
	quest_label.text = _build_quest_text()

	# Stats display
	var stage := GameState.get_growth_stage().replace("_", " ").capitalize()
	stats_label.text = "Growth: %s (Total Lv %d)\nPermissions %d | Plumbing %d\nCommands: %s" % [
		stage,
		GameState.get_total_level(),
		GameState.get_skill_level("permissions"),
		GameState.get_skill_level("plumbing"),
		", ".join(_command_labels())
	]
	if info_label.text.is_empty():
		_set_info_text("Click the castle courtyard to walk. Click a character or terminal when you are close enough to interact.")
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
	guide_terminal_button.disabled = not GameState.has_flag("met_castle_steward")
	guide_terminal_button.text = "Open Guide Terminal" if not guide_terminal_button.disabled else "Guide Terminal Locked"

	creature_button.disabled = not _can_open_creature_event()
	creature_button.text = "Help Current Creature"

	boss_button.disabled = not _can_face_boss()
	boss_button.text = "Face Stone Gargoyle King" if not boss_button.disabled else "Boss Locked"

	workshop_button.disabled = not GameState.has_flag("castle_workshop_unlocked")
	workshop_button.text = "Open Command Workshop" if not workshop_button.disabled else "Command Workshop Locked"

	mission_board_button.disabled = not GameState.has_flag("met_castle_steward")
	mission_board_button.text = "Mission Board" if not mission_board_button.disabled else "Mission Board Locked"

	expedition_button.disabled = not GameState.has_flag("met_castle_steward")
	expedition_button.text = "Expeditions" if not expedition_button.disabled else "Expeditions Locked"

	quest_button.disabled = false
	quest_button.text = "Open Quest Journal"


func _configure_parent_helper() -> void:
	var tips: Array[String] = []
	tips.append("Zone: Config Castle (/etc) -- permissions and plumbing commands.")
	if not current_event.is_empty():
		tips.append("Current creature: %s needs %s." % [
			str(current_event.get("name", "Creature")),
			UI_TEXT.command(str(current_event.get("required_command", "chmod")))
		])
	parent_helper.call("configure", GameState.get_current_directory(), GameState.profile.get("unlocked_commands", []), tips)


func _build_quest_text() -> String:
	var lines: Array[String] = ["Explore the castle and learn permissions and plumbing commands."]
	lines.append_array(_build_chain_quest_lines())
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

	# Fall back to an empty event.
	current_event = {}
	_update_event_art()


func _update_event_art() -> void:
	if current_event.is_empty():
		event_name_label.text = ""
		return
	var display_name: String = str(current_event.get("name", current_event.get("creature_name", "Creature")))
	var creature_id: String = str(current_event.get("id", ""))
	if event_sprite != null:
		event_sprite.texture = EVENT_TEXTURES.get(creature_id, DEFAULT_CREATURE_TEXTURE)
	event_name_label.text = "%s\nNeeds %s" % [display_name, str(current_event.get("required_command", "chmod"))]


func _maybe_show_arrival_intro() -> void:
	if GameState.has_flag("seen_castle_arrival"):
		return
	_show_dialogue("castle_arrival_intro", "Arriving at Config Castle")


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

	var hotspot: Area2D = hotspot_map.get(hotspot_id)
	if hotspot == null:
		return

	if player.global_position.distance_to(hotspot.global_position) <= INTERACTION_RANGE:
		pending_interaction_id = ""
		_trigger_interaction(hotspot_id)
	else:
		pending_interaction_id = hotspot_id
		_set_info_text("Walk closer to %s." % str(hotspot_titles.get(hotspot_id, "that spot")))
		player.move_to(_approach_point(hotspot.global_position))


func _approach_point(target_position: Vector2) -> Vector2:
	var direction := (player.global_position - target_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.DOWN
	return target_position + direction * 74.0


func _trigger_interaction(hotspot_id: String) -> void:
	match hotspot_id:
		"steward":
			_on_steward_button_pressed()
		"pipe_master":
			_on_pipe_master_button_pressed()
		"guide_terminal":
			_on_guide_terminal_button_pressed()
		"creature_event":
			_on_creature_button_pressed()
		"boss":
			_on_boss_button_pressed()
		"castle_gate", "throne_room", "library", "dungeon", "pipe_works":
			_open_castle_room_terminal(hotspot_id)
		"home_gate":
			_set_info_text("The drawbridge lowers toward the Home Folder Forest...")
			emit_signal("zone_gate_requested", "home_forest")
		"var_gate":
			_set_info_text("The mossy path descends toward the Log Swamp...")
			emit_signal("zone_gate_requested", "log_swamp")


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
	_set_info_text("The puppy pads across the castle courtyard, claws clicking on stone.")


func _is_press_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if event is InputEventScreenTouch:
		return event.pressed
	return false


func _on_player_move_finished() -> void:
	if pending_interaction_id.is_empty():
		return
	var target_id := pending_interaction_id
	pending_interaction_id = ""
	_request_interaction(target_id)


func _on_steward_button_pressed() -> void:
	var dialogue_key := "castle_steward_default"
	if not GameState.has_flag("met_castle_steward"):
		dialogue_key = "castle_steward_intro"
	_set_info_text("The Castle Steward adjusts his monocle and unfurls a scroll of permissions.")
	_show_dialogue(dialogue_key, "Castle Steward")


func _on_pipe_master_button_pressed() -> void:
	var dialogue_key := "pipe_master_default"
	if not GameState.has_flag("met_pipe_master"):
		dialogue_key = "pipe_master_intro"
	_set_info_text("The Pipe Master taps a brass valve with his wrench, listening to the flow.")
	_show_dialogue(dialogue_key, "Pipe Master")


func _on_guide_terminal_button_pressed() -> void:
	if not GameState.has_flag("met_castle_steward"):
		_set_info_text("The Castle Steward should introduce the guide terminal first.")
		return
	_set_info_text("The guide terminal glows with runes, ready to translate icons into real Linux commands.")
	var modal: Control = load(GUIDE_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"cwd": GameState.get_current_directory(),
		"title": "Castle Guide Terminal",
		"helper_text": "Tap a command icon or type a real command. Permissions and plumbing commands are taught here."
	})


func _on_creature_button_pressed() -> void:
	if not GameState.has_flag("met_castle_steward"):
		_set_info_text("Talk to the Castle Steward first so the quest can begin.")
		return
	if not _can_open_creature_event():
		_set_info_text("No creature encounter is ready in the castle right now.")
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
			UI_TEXT.command(str(_wander_encounter_data.get("required_command", "chmod")))
		])
		var wander_modal: Control = load(WANDER_ENCOUNTER_PATH).instantiate()
		_open_modal(wander_modal, {
			"encounter_data": _wander_encounter_data
		})
		return

	_set_info_text("%s needs help with %s." % [
		str(current_event.get("name", "A creature")),
		UI_TEXT.command(str(current_event.get("required_command", "chmod")))
	])
	var modal: Control = load(EVENT_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"event": current_event
	})


func _on_boss_button_pressed() -> void:
	if not _can_face_boss():
		_set_info_text("The Stone Gargoyle King sits motionless atop the tower. You are not yet ready.")
		return
	_set_info_text("The Stone Gargoyle King awakens! Its stone shell cracks as ancient runes blaze to life.")
	var modal: Control = load(OLD_TANGLESTACK_PATH).instantiate()
	_open_modal(modal, {
		"boss": world_data.get("boss_preview", {})
	})


func _on_workshop_button_pressed() -> void:
	if not GameState.has_flag("castle_workshop_unlocked"):
		_set_info_text("The Command Workshop unlocks after completing the castle quest chain.")
		return
	_set_info_text("The Castle Steward opens the Command Workshop. Improve your permission and plumbing tools here.")
	var modal: Control = load(COMMAND_WORKSHOP_PANEL_PATH).instantiate()
	_open_modal(modal, {})


func _on_mission_board_button_pressed() -> void:
	if not GameState.has_flag("met_castle_steward"):
		_set_info_text("Meet the Castle Steward before visiting the Mission Board.")
		return
	_set_info_text("The castle noticeboard displays royal tasks. Pick a repeatable mission for bonus XP and loot.")
	var modal: Control = load(MISSION_BOARD_PANEL_PATH).instantiate()
	_open_modal(modal, { "module_id": MODULE_ID })
	if modal.has_signal("mission_accepted"):
		modal.mission_accepted.connect(_on_mission_accepted)
	if modal.has_signal("mission_completed"):
		modal.mission_completed.connect(_on_mission_completed)


func _on_mission_accepted(mission_id: String) -> void:
	_set_info_text("Mission accepted: %s. Complete castle encounters to make progress." % mission_id.replace("_", " ").capitalize())
	_refresh_hud()


func _on_mission_completed(mission_id: String) -> void:
	_set_info_text("Mission complete! Rewards collected for %s." % mission_id.replace("_", " ").capitalize())
	_refresh_hud()


func _on_expedition_button_pressed() -> void:
	if not GameState.has_flag("met_castle_steward"):
		_set_info_text("Talk to the Castle Steward first before heading on expeditions.")
		return
	_set_info_text("Choose an expedition to explore deeper into the castle.")
	var encounters_data: Variant = ModuleRegistry.get_content(MODULE_ID, "encounters")
	var modal: Control = load(EXPEDITION_SELECT_PATH).instantiate()
	_open_modal(modal, {
		"module_id": MODULE_ID,
		"encounters_data": encounters_data
	})
	if modal.has_signal("expedition_completed"):
		modal.expedition_completed.connect(_on_expedition_completed)


func _on_expedition_completed(_expedition_id: String) -> void:
	_set_info_text("Expedition complete! Your pack is heavier with castle loot.")
	_refresh_hud()


func _on_quest_button_pressed() -> void:
	_set_info_text("The quest journal opens with the current task, progress, and next step.")
	var modal: Control = load(QUEST_PANEL_PATH).instantiate()
	_open_modal(modal, {
		"current_event": current_event
	})


func _open_castle_room_terminal(room_id: String) -> void:
	var room_name := str(folder_house_paths.get(room_id, ""))
	if room_name.is_empty():
		return

	var target_path := "/etc/%s" % room_name
	_set_info_text("%s opens onto the real Linux path %s." % [str(hotspot_titles.get(room_id, "This room")), target_path])

	var modal: Control = load(GUIDE_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"cwd": target_path,
		"title": "%s" % _room_label(room_id),
		"helper_text": "This castle room matches the real Linux folder %s. Tap an icon or type a learned command to explore it." % target_path
	})


func _on_save_button_pressed() -> void:
	GameState.save()
	_set_info_text("Progress saved. The castle scribe records your deeds.")


func _on_inventory_button_pressed() -> void:
	_set_info_text("The puppy rummages through his satchel.")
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
		"castle_arrival_intro":
			GameState.set_flag("seen_castle_arrival", true)
			_set_info_text("Click the courtyard to walk. Talk to the Castle Steward for your first lesson.")
		"castle_steward_intro":
			if not GameState.has_flag("met_castle_steward"):
				GameState.set_flag("met_castle_steward", true)
				if GameState.unlock_command("chmod"):
					_set_info_text("The Castle Steward teaches a new command: %s. This is the Key Ring of permissions." % UI_TEXT.command("chmod"))
					var skill_for_chmod := ThemeManager.get_command_skill("chmod")
					if not skill_for_chmod.is_empty():
						GameState.award_xp(skill_for_chmod, COMMAND_LEARN_XP)
		"pipe_master_intro":
			if not GameState.has_flag("met_pipe_master"):
				GameState.set_flag("met_pipe_master", true)
				if GameState.unlock_command("pipe"):
					_set_info_text("The Pipe Master teaches a new command: %s. This is the Tunnel that chains commands." % UI_TEXT.command("pipe"))
					var skill_for_pipe := ThemeManager.get_command_skill("pipe")
					if not skill_for_pipe.is_empty():
						GameState.award_xp(skill_for_pipe, COMMAND_LEARN_XP)
		_:
			pass
	_refresh_hud()


func _on_event_resolved(event_id: String) -> void:
	# Award XP for the creature encounter.
	var resolved_event := current_event
	if resolved_event.is_empty():
		resolved_event = _find_world_event(event_id)
	var required_command := str(resolved_event.get("required_command", ""))
	if not required_command.is_empty():
		var skill_id := ThemeManager.get_command_skill(required_command)
		if not skill_id.is_empty():
			var xp_amount: int = rng.randi_range(CREATURE_XP_MIN, CREATURE_XP_MAX)
			GameState.award_xp(skill_id, xp_amount)

	# Roll loot.
	var loot_table_id := str(resolved_event.get("loot_table", "castle_common"))
	if LootSystem.has_table(loot_table_id):
		var loot := LootSystem.roll_loot(loot_table_id, GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	# Quest chain progress.
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	# Mission board progress.
	if not required_command.is_empty():
		var progressed := MissionTracker.check_encounter_progress(required_command)
		for mid: String in progressed:
			if MissionTracker.is_mission_complete(mid):
				_set_info_text("Mission ready to turn in! Visit the Mission Board to collect rewards.")

	_set_info_text("The castle halls quiet down as another creature is helped.")
	_pick_current_event()
	_refresh_hud()


func _on_boss_cleared(_boss_id: String) -> void:
	# Award boss XP split between permissions and plumbing.
	GameState.award_xp("permissions", BOSS_XP_AMOUNT)
	GameState.award_xp("plumbing", BOSS_XP_AMOUNT)
	GameState.record_boss_kill("stone_gargoyle_king")

	# Roll boss loot table.
	if LootSystem.has_table("castle_boss"):
		var loot := LootSystem.roll_loot("castle_boss", GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	GameState.set_flag("castle_workshop_unlocked", true)
	_set_info_text("The Stone Gargoyle King crumbles! Its stone fragments scatter across the tower. The Command Workshop is now open.")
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
		var quest_id := str(status.get("quest_id", ""))
		var quest_data_entry: Dictionary = quest_chain_manager.get_quest_by_id(quest_id)
		var rewards: Dictionary = quest_chain_manager.complete_current_quest()
		# Show completion dialogue.
		var dialogue_key := str(quest_data_entry.get("dialogue_complete", ""))
		if not dialogue_key.is_empty():
			_show_dialogue(dialogue_key, "Quest Complete: %s" % str(quest_data_entry.get("title", "Quest")))
		# Show loot feedback for item rewards.
		var items: Array = rewards.get("items", [])
		if not items.is_empty():
			FeedbackManager.show_loot_drop(items)
		# If there is a next quest, start it.
		var next_quest_id := str(rewards.get("next_quest", ""))
		if not next_quest_id.is_empty() and next_quest_id != "null":
			var next_quest: Dictionary = quest_chain_manager.start_next_quest()
			if not next_quest.is_empty():
				var start_dialogue := str(next_quest.get("dialogue_start", ""))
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
	_show_dialogue("quest_castle_intro_10_complete", "Castle Quest Chain Complete!")
	_set_info_text("You have completed the entire Config Castle quest chain! The Steward bows with respect.")
	GameState.set_flag("castle_workshop_unlocked", true)
	_refresh_hud()


func _on_chain_objective_progressed(_quest_id: String, _objective_index: int, _current: int, _required: int) -> void:
	_refresh_hud()


func _on_terminal_command_success(result: Dictionary) -> void:
	var command_name := str(result.get("command", ""))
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
		chain_lines.append("--- Castle Steward's Lessons: All Complete! ---")
		return chain_lines

	var current: Dictionary = quest_chain_manager.get_current_quest()
	if current.is_empty():
		return chain_lines

	var progress: Dictionary = quest_chain_manager.get_chain_progress()
	chain_lines.append("--- Castle Steward's Lessons (%d/%d) ---" % [int(progress.get("current_index", 0)) + 1, int(progress.get("total", 0))])
	chain_lines.append(str(current.get("title", "Quest")))

	var quest_id := str(current.get("id", ""))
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
		var marker := "[Done]" if cur >= req else "[ ]"
		chain_lines.append("%s %s (%d/%d)" % [marker, str(obj.get("description", "")), cur, req])

	return chain_lines


func _room_label(room_id: String) -> String:
	match room_id:
		"castle_gate":
			return "Castle Gate"
		"throne_room":
			return "Throne Room"
		"library":
			return "Royal Library"
		"dungeon":
			return "Dungeon"
		"pipe_works":
			return "Pipe Works"
		_:
			return "Castle Room"


func _find_world_event(event_id: String) -> Dictionary:
	var hotspots: Array = world_data.get("hotspots", [])
	for hotspot_data: Variant in hotspots:
		if hotspot_data is Dictionary and str(hotspot_data.get("id", "")) == event_id:
			return (hotspot_data as Dictionary).duplicate(true)
	return {}


func _can_open_creature_event() -> bool:
	if not GameState.has_flag("met_castle_steward"):
		return false
	return not current_event.is_empty()


func _can_face_boss() -> bool:
	if not GameState.has_flag("met_castle_steward"):
		return false
	# Boss is available once the chain reaches quest 10 or chain is complete.
	if quest_chain_manager == null:
		return false
	var progress: Dictionary = quest_chain_manager.get_chain_progress()
	var current_index: int = int(progress.get("current_index", 0))
	return current_index >= 9 or quest_chain_manager.is_chain_complete()


func _hide_legacy_backgrounds() -> void:
	for node_name: String in ["StoneSky", "Courtyard", "Moat", "MoatInner", "MainPath", "SidePath", "PipePath"]:
		var node: Node = get_node_or_null(node_name)
		if node != null:
			node.visible = false


# -- Wander & Discover --

func _update_wander_encounter() -> void:
	_wander_encounter_data = {}
	_wander_hotspot_id = ""
	if hotspot_manager == null:
		return
	var active := hotspot_manager.get_active_hotspot_encounters()
	if active.is_empty():
		return
	for hid: String in active.keys():
		_wander_hotspot_id = hid
		_wander_encounter_data = active[hid]
		break


func _on_hotspot_refresh_timer() -> void:
	if hotspot_manager == null:
		return
	var refreshed := hotspot_manager.refresh_all_expired()
	if not refreshed.is_empty():
		_update_wander_encounter()
		_pick_current_event()
		_refresh_hud()


func _on_wander_encounter_resolved(_encounter_id: String) -> void:
	if hotspot_manager != null and not _wander_hotspot_id.is_empty():
		hotspot_manager.mark_completed(_wander_hotspot_id)

	var required_command := str(_wander_encounter_data.get("required_command", ""))
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	_wander_encounter_data = {}
	_wander_hotspot_id = ""
	_update_wander_encounter()

	_set_info_text("The castle halls settle as another creature finds its way.")
	_pick_current_event()
	_refresh_hud()
