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

const EVENT_TEXTURES := {
	"letter_mouse": preload("res://assets/world/letter_mouse.svg"),
	"picture_bird": preload("res://assets/world/picture_bird.svg"),
	"song_cricket": preload("res://assets/world/song_cricket.svg")
}

const INTERACTION_RANGE := 110.0

## Module ID used for content loading.  Switched from "core_v1" to "home_forest".
const MODULE_ID := "home_forest"
## Legacy module kept for backward-compatible quest data ("the_lost_files").
const LEGACY_MODULE_ID := "core_v1"

## XP amounts awarded by the new systems.
const CREATURE_XP_MIN := 15
const CREATURE_XP_MAX := 25
const BOSS_XP_AMOUNT := 50
const COMMAND_LEARN_XP := 10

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
var event_sprite: Sprite2D  # Creature hotspot sprite — updated dynamically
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
	"bob": "Wise Old Bob",
	"guide_terminal": "the Guide Terminal",
	"creature_event": "the misplaced creature",
	"boss": "Old Tanglestack",
	"documents": "the Documents house",
	"pictures": "the Pictures house",
	"music": "the Music house",
	"quarantine": "the Quarantine house",
	"var_gate": "the Log Swamp (/var)",
	"opt_gate": "Config Castle (/etc)",
	"tmp_gate": "/tmp"
}
var folder_house_paths: Dictionary = {
	"documents": "Documents",
	"pictures": "Pictures",
	"music": "Music",
	"quarantine": "Quarantine"
}
var rng := RandomNumberGenerator.new()
var quest_chain_manager: RefCounted = null
var hotspot_manager: HotspotManager = null
var _wander_encounter_data: Dictionary = {}   # current wander encounter from hotspot
var _wander_hotspot_id: String = ""           # hotspot id for current wander encounter
var _hotspot_refresh_timer: Timer = null

func _ready() -> void:
	rng.randomize()
	# Paint tilemap background behind all existing nodes
	ZoneTilemapPainter.setup_zone_background(self, "forest")
	# Hide legacy flat-color polygons and paths
	_hide_legacy_backgrounds()
	# Set camera limits to map bounds (30 cols x 18 rows x 64px per tile)
	player.set_camera_limits(0, 0, 30 * 64, 18 * 64)
	ThemeManager.apply_to($HUDLayer/HUDMargin)
	ThemeManager.apply_to($HUDLayer/ModalLayer)
	event_sprite = $Hotspots/CreatureHotspot.get_node_or_null("Sprite")
	LinuxSim.ensure_profile_filesystem()

	# Load content from the new home_forest module first; fall back to core_v1
	# for any legacy keys that only exist there (e.g. "the_lost_files" quest).
	var hf_quest_data = ModuleRegistry.get_content(MODULE_ID, "quests")
	var legacy_quest_data = ModuleRegistry.get_content(LEGACY_MODULE_ID, "quests")
	# home_forest quests use an array under "quests"; legacy uses a flat dict.
	# Merge: keep legacy dict as the base so "the_lost_files" key stays accessible,
	# then layer any new-format quest data on top.
	if legacy_quest_data is Dictionary:
		quest_data = legacy_quest_data.duplicate(true)
	if hf_quest_data is Dictionary:
		quest_data.merge(hf_quest_data, false)

	world_data = ModuleRegistry.get_content(MODULE_ID, "world")
	if world_data.is_empty():
		world_data = ModuleRegistry.get_content(LEGACY_MODULE_ID, "world")
	# Merge misplaced_creatures from legacy module if not present in home_forest
	if not world_data.has("misplaced_creatures"):
		var legacy_world: Variant = ModuleRegistry.get_content(LEGACY_MODULE_ID, "world")
		if legacy_world is Dictionary and legacy_world.has("misplaced_creatures"):
			world_data["misplaced_creatures"] = legacy_world["misplaced_creatures"]
		if legacy_world is Dictionary and legacy_world.has("boss_preview") and not world_data.has("boss_preview"):
			world_data["boss_preview"] = legacy_world["boss_preview"]

	var hf_dialogue = ModuleRegistry.get_content(MODULE_ID, "dialogue")
	var legacy_dialogue = ModuleRegistry.get_content(LEGACY_MODULE_ID, "dialogue")
	if legacy_dialogue is Dictionary:
		dialogue_data = legacy_dialogue.duplicate(true)
	if hf_dialogue is Dictionary:
		dialogue_data.merge(hf_dialogue, true)

	# ── Quest Chain Manager setup ────────────────────────────────────────────
	if hf_quest_data is Dictionary and hf_quest_data.has("quests"):
		quest_chain_manager = QuestChainManagerScript.new()
		quest_chain_manager.load_chain(hf_quest_data)
		quest_chain_manager.quest_started.connect(_on_chain_quest_started)
		quest_chain_manager.quest_completed.connect(_on_chain_quest_completed)
		quest_chain_manager.chain_completed.connect(_on_chain_completed)
		quest_chain_manager.objective_progressed.connect(_on_chain_objective_progressed)

	# ── Wander & Discover: Hotspot Manager setup ─────────────────────────────
	var encounters_data = ModuleRegistry.get_content(MODULE_ID, "encounters")
	var creatures_data = ModuleRegistry.get_content(MODULE_ID, "creatures")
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
		"bob": $Hotspots/BobHotspot,
		"guide_terminal": $Hotspots/GuideTerminalHotspot,
		"creature_event": $Hotspots/CreatureHotspot,
		"boss": $Hotspots/BossHotspot,
		"documents": $Hotspots/DocumentsHotspot,
		"pictures": $Hotspots/PicturesHotspot,
		"music": $Hotspots/MusicHotspot,
		"quarantine": $Hotspots/QuarantineHotspot,
		"var_gate": $Hotspots/VarGateHotspot,
		"opt_gate": $Hotspots/OptGateHotspot,
		"tmp_gate": $Hotspots/TmpGateHotspot
	}

	for hotspot_id in hotspot_map.keys():
		var area: Area2D = hotspot_map[hotspot_id]
		area.input_event.connect(_on_hotspot_input.bind(str(hotspot_id)))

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
	# Region label with progressive reveal: show real path once any skill >= 10
	var region_text := "Home Folder Forest"
	var max_skill := maxi(
		maxi(GameState.get_skill_level("pathfinding"), GameState.get_skill_level("scouting")),
		maxi(GameState.get_skill_level("construction"), GameState.get_skill_level("crafting"))
	)
	if max_skill >= 10:
		region_text += "  (/home)"
	region_label.text = region_text

	path_label.text = "Current path: %s" % GameState.get_current_directory()
	quest_label.text = _build_quest_text()

	# Stats display with new skill system
	var stage := GameState.get_growth_stage().replace("_", " ").capitalize()
	stats_label.text = "Growth: %s (Total Lv %d)\nPathfinding %d | Scouting %d | Construction %d | Crafting %d\nCommands: %s" % [
		stage,
		GameState.get_total_level(),
		GameState.get_skill_level("pathfinding"),
		GameState.get_skill_level("scouting"),
		GameState.get_skill_level("construction"),
		GameState.get_skill_level("crafting"),
		", ".join(_command_labels())
	]
	if info_label.text.is_empty():
		_set_info_text("Click the forest to walk. Click a character or terminal when you are close enough to interact.")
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
	for command_id in GameState.profile.get("unlocked_commands", []):
		labels.append(str(command_id))
	return labels

func _refresh_action_buttons() -> void:
	guide_terminal_button.disabled = not GameState.has_flag("met_wise_old_bob")
	guide_terminal_button.text = "Open Guide Terminal" if not guide_terminal_button.disabled else "Guide Terminal Locked"

	creature_button.disabled = not _can_open_creature_event()
	creature_button.text = "Help Current Creature"
	if GameState.is_quest_boss_unlocked("the_lost_files") and not GameState.is_quest_completed("the_lost_files"):
		creature_button.text = "Creature Tasks Complete"

	boss_button.disabled = not _can_face_boss()
	boss_button.text = "Face Old Tanglestack" if not boss_button.disabled else "Boss Locked"

	workshop_button.disabled = not GameState.is_workshop_unlocked("the_lost_files")
	workshop_button.text = "Open Command Workshop" if not workshop_button.disabled else "Command Workshop Locked"
	mission_board_button.disabled = not GameState.has_flag("met_wise_old_bob")
	mission_board_button.text = "Mission Board" if not mission_board_button.disabled else "Mission Board Locked"

	expedition_button.disabled = not GameState.has_flag("met_wise_old_bob")
	expedition_button.text = "Expeditions" if not expedition_button.disabled else "Expeditions Locked"

	quest_button.disabled = false
	quest_button.text = "Open Quest Journal"

func _configure_parent_helper() -> void:
	var quest: Dictionary = quest_data.get("the_lost_files", {})
	var tips: Array = quest.get("parent_helper", []).duplicate()
	tips.append("Quest state: %s" % GameState.get_quest_status("the_lost_files"))
	if not current_event.is_empty():
		tips.append("Current creature: %s needs %s near %s." % [
			str(current_event.get("name", "Creature")),
			UI_TEXT.command(str(current_event.get("required_command", "pwd"))),
			UI_TEXT.path(LinuxSim.format_path(str(current_event.get("terminal_cwd", "/home/<user>"))))
		])
	parent_helper.call("configure", GameState.get_current_directory(), GameState.profile.get("unlocked_commands", []), tips)

func _build_quest_text() -> String:
	var quest: Dictionary = quest_data.get("the_lost_files", {})
	var state := GameState.get_quest_state("the_lost_files")
	var helped: Array = state.get("creatures_helped", [])
	var required: Array = _required_creature_ids()
	var lines: Array[String] = [str(quest.get("summary", "Help the lost file-creatures find their folders."))]

	match str(state.get("status", "not_started")):
		"not_started":
			lines.append("Next: Meet Wise Old Bob.")
		"in_progress":
			lines.append("Creatures helped: %d/%d" % [helped.size(), required.size()])
			for creature_id in required:
				var event_data := _find_world_event(str(creature_id))
				var marker := "[Done]" if helped.has(creature_id) else "[ ]"
				lines.append("%s %s" % [marker, str(event_data.get("name", creature_id))])
		"boss_ready":
			lines.append(str(quest.get("boss_unlock_text", "The boss path is open.")))
			lines.append("Next: Face Old Tanglestack with %s." % UI_TEXT.command("mv"))
		"completed":
			lines.append(str(quest.get("completion_text", "Quest complete.")))
			lines.append("Workshop unlocked. Boss and creature encounters can now be repeated.")
		_:
			lines.append("Quest state: %s" % str(state.get("status", "unknown")))

	if not current_event.is_empty() and _can_open_creature_event():
		lines.append("Current encounter: %s wants to reach %s using %s." % [
			str(current_event.get("name", "Creature")),
			str(current_event.get("home", "home")),
			UI_TEXT.command(str(current_event.get("required_command", "pwd")))
		])

	# ── Chain quest progress ────────────────────────────────────────────────
	lines.append_array(_build_chain_quest_lines())

	return "\n".join(lines)

func _pick_current_event() -> void:
	var state := GameState.get_quest_state("the_lost_files")
	var helped: Array = state.get("creatures_helped", [])
	var events: Array = world_data.get("misplaced_creatures", [])

	if not bool(state.get("completed", false)):
		if bool(state.get("boss_unlocked", false)):
			current_event = {}
			return
		for creature_id in _required_creature_ids():
			if helped.has(creature_id):
				continue
			var event_data := _find_world_event(str(creature_id))
			if event_data.is_empty():
				continue
			if GameState.has_command(str(event_data.get("required_command", "pwd"))):
				current_event = event_data
				_update_event_art()
				return
		current_event = {}
		return

	# Post-quest: prefer wander encounter from hotspot manager if available.
	_update_wander_encounter()
	if not _wander_encounter_data.is_empty():
		# Populate current_event from the wander encounter for HUD display.
		current_event = _wander_encounter_data.duplicate(true)
		# Use creature_name as "name" for legacy display compatibility.
		if not current_event.has("name") and current_event.has("creature_name"):
			current_event["name"] = current_event["creature_name"]
		_update_event_art()
		return

	var available: Array = []
	for event_data in events:
		if GameState.has_command(str(event_data.get("required_command", "pwd"))):
			available.append(event_data)
	if available.is_empty():
		current_event = {}
		return
	current_event = available[rng.randi_range(0, available.size() - 1)].duplicate(true)
	_update_event_art()

func _update_event_art() -> void:
	if current_event.is_empty():
		event_name_label.text = ""
		return
	var display_name: String = str(current_event.get("name", current_event.get("creature_name", "Creature")))
	if event_sprite != null:
		event_sprite.texture = EVENT_TEXTURES.get(str(current_event.get("id", "letter_mouse")), EVENT_TEXTURES["letter_mouse"])
	event_name_label.text = "%s\nNeeds %s" % [display_name, str(current_event.get("required_command", "pwd"))]

func _maybe_show_arrival_intro() -> void:
	if GameState.has_flag("seen_arrival_intro"):
		return
	_show_dialogue("arrival_intro", "A Strange Arrival")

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
		"bob":
			_on_talk_button_pressed()
		"guide_terminal":
			_on_guide_terminal_button_pressed()
		"creature_event":
			_on_creature_button_pressed()
		"boss":
			_on_boss_button_pressed()
		"documents", "pictures", "music", "quarantine":
			_enter_folder_house(hotspot_id)
		"var_gate":
			_set_info_text("The path winds into the murky Log Swamp...")
			emit_signal("zone_gate_requested", "log_swamp")
		"opt_gate":
			_set_info_text("The drawbridge creaks open toward Config Castle...")
			emit_signal("zone_gate_requested", "config_castle")
		"tmp_gate":
			_set_info_text("The /tmp path is locked for now. Wise Old Bob says we will reach it later.")
			_show_dialogue("locked_path_hint", "Locked Path")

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
	_set_info_text("The puppy pads through Home Folder Forest.")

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

func _on_talk_button_pressed() -> void:
	var dialogue_key := "wise_old_bob_repeat"
	if not GameState.has_flag("met_wise_old_bob"):
		dialogue_key = "wise_old_bob_intro"
	elif GameState.is_quest_completed("the_lost_files"):
		dialogue_key = "wise_old_bob_workshop"
	elif GameState.has_command("cd"):
		dialogue_key = "wise_old_bob_after_cd"
	_set_info_text("Wise Old Bob flicks his tail and settles into a patient teaching posture.")
	_show_dialogue(dialogue_key, "Wise Old Bob")

func _on_guide_terminal_button_pressed() -> void:
	if not GameState.has_flag("met_wise_old_bob"):
		_set_info_text("Wise Old Bob should introduce the guide terminal first.")
		return
	_set_info_text("The guide terminal hums softly, ready to translate icons into real Linux commands.")
	var modal: Control = load(GUIDE_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"cwd": GameState.get_current_directory(),
		"title": "Guide Terminal",
		"helper_text": "Tap a command icon or type the real command. The path shown here is the same path the game world is using."
	})

func _on_creature_button_pressed() -> void:
	if not GameState.has_flag("met_wise_old_bob"):
		_set_info_text("Talk to Wise Old Bob first so the quest can begin.")
		return
	if not _can_open_creature_event():
		if GameState.is_quest_boss_unlocked("the_lost_files") and not GameState.is_quest_completed("the_lost_files"):
			_set_info_text(str(quest_data.get("the_lost_files", {}).get("boss_unlock_text", "Old Tanglestack is the next problem to solve.")))
		else:
			_set_info_text("No guided creature task is ready yet.")
		return
	if current_event.is_empty():
		_pick_current_event()
	if current_event.is_empty():
		_set_info_text("No creature event is ready right now.")
		return
	# If a wander encounter is active, open the new WanderEncounterPanel.
	if not _wander_encounter_data.is_empty() and not _wander_hotspot_id.is_empty():
		var wander_name: String = str(_wander_encounter_data.get("creature_name", "A creature"))
		_set_info_text("%s needs help! Use %s." % [
			wander_name,
			UI_TEXT.command(str(_wander_encounter_data.get("required_command", "pwd")))
		])
		var wander_modal: Control = load(WANDER_ENCOUNTER_PATH).instantiate()
		_open_modal(wander_modal, {
			"encounter_data": _wander_encounter_data
		})
		return

	_set_info_text("%s needs help getting back to %s with %s." % [
		str(current_event.get("name", "A creature")),
		str(current_event.get("home", "home")),
		UI_TEXT.command(str(current_event.get("required_command", "pwd")))
	])
	var modal: Control = load(EVENT_TERMINAL_PATH).instantiate()
	_open_modal(modal, {
		"event": current_event
	})

func _on_boss_button_pressed() -> void:
	if not _can_face_boss():
		var remaining := _remaining_story_creatures()
		_set_info_text("Old Tanglestack is still out of reach. Remaining creature tasks: %d." % remaining.size())
		return
	_set_info_text("Old Tanglestack is blocking the Quarantine trail again.")
	var modal: Control = load(OLD_TANGLESTACK_PATH).instantiate()
	_open_modal(modal, {
		"boss": world_data.get("boss_preview", {})
	})

func _on_workshop_button_pressed() -> void:
	if not GameState.is_workshop_unlocked("the_lost_files"):
		_set_info_text("The Command Workshop unlocks after finishing The Lost Files.")
		return
	_set_info_text("Wise Old Bob opens the Command Workshop. This is where helper rarities improve.")
	var modal: Control = load(COMMAND_WORKSHOP_PANEL_PATH).instantiate()
	_open_modal(modal, {})

func _on_mission_board_button_pressed() -> void:
	if not GameState.has_flag("met_wise_old_bob"):
		_set_info_text("Meet Wise Old Bob before visiting the Mission Board.")
		return
	_set_info_text("Taskmaster Chip opens the Mission Board. Pick a repeatable task for bonus XP and loot.")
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
	if not GameState.has_flag("met_wise_old_bob"):
		_set_info_text("Talk to Wise Old Bob first before heading on expeditions.")
		return
	_set_info_text("Choose an expedition to explore deeper into the forest.")
	var encounters_data = ModuleRegistry.get_content(MODULE_ID, "encounters")
	var modal: Control = load(EXPEDITION_SELECT_PATH).instantiate()
	_open_modal(modal, {
		"module_id": MODULE_ID,
		"encounters_data": encounters_data
	})
	if modal.has_signal("expedition_completed"):
		modal.expedition_completed.connect(_on_expedition_completed)

func _on_expedition_completed(_expedition_id: String) -> void:
	_set_info_text("Expedition complete! Your pack is heavier with new loot.")
	_refresh_hud()

func _on_quest_button_pressed() -> void:
	_set_info_text("The quest journal opens with the current task, progress, and next step.")
	var modal: Control = load(QUEST_PANEL_PATH).instantiate()
	_open_modal(modal, {
		"current_event": current_event
	})

func _enter_folder_house(folder_id: String) -> void:
	_set_info_text("Entering the %s house..." % _folder_house_label(folder_id))
	emit_signal("zone_gate_requested", "interior:%s:home_forest" % folder_id)

func _on_save_button_pressed() -> void:
	GameState.save()
	_set_info_text("Progress saved. Browser builds will store this in the local save path.")

func _on_inventory_button_pressed() -> void:
	_set_info_text("The puppy checks his pack. The Compass lives in the inventory now.")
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
		"arrival_intro":
			GameState.set_flag("seen_arrival_intro", true)
			_set_info_text("Click the ground to walk. Click Wise Old Bob when you want your first lesson.")
		"wise_old_bob_intro":
			if not GameState.has_flag("met_wise_old_bob"):
				GameState.set_flag("met_wise_old_bob", true)
				GameState.start_quest("the_lost_files")
				if GameState.unlock_command("ls"):
					_set_info_text("Wise Old Bob teaches a new command: %s and hands over the Lantern tool." % UI_TEXT.command("ls"))
					# Award XP for learning a new command
					var skill_for_ls := ThemeManager.get_command_skill("ls")
					if not skill_for_ls.is_empty():
						GameState.award_xp(skill_for_ls, COMMAND_LEARN_XP)
		"wise_old_bob_after_cd":
			_set_info_text("Wise Old Bob nods. You are ready to experiment with more precise movement commands like %s." % UI_TEXT.command("mv"))
		"wise_old_bob_workshop":
			_set_info_text("Wise Old Bob reminds you that the workshop improves helpers, not Linux truth.")
		_:
			pass
	_refresh_hud()

func _on_event_resolved(event_id: String) -> void:
	# Award XP for the creature encounter based on the required command's skill
	var resolved_event := current_event
	if resolved_event.is_empty():
		resolved_event = _find_world_event(event_id)
	var required_command := str(resolved_event.get("required_command", ""))
	if not required_command.is_empty():
		var skill_id := ThemeManager.get_command_skill(required_command)
		if not skill_id.is_empty():
			var xp_amount := rng.randi_range(CREATURE_XP_MIN, CREATURE_XP_MAX)
			GameState.award_xp(skill_id, xp_amount)

	# Roll loot from the creature encounter's loot table if present
	var loot_table_id := str(resolved_event.get("loot_table", ""))
	if loot_table_id.is_empty():
		# Fall back to a generic forest creature loot table
		loot_table_id = "forest_common"
	if LootSystem.has_table(loot_table_id):
		var loot := LootSystem.roll_loot(loot_table_id, GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	# Quest chain progress — record the command used in the creature encounter.
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	# Mission board progress — check if any active mission matches this encounter's command
	if not required_command.is_empty():
		var progressed := MissionTracker.check_encounter_progress(required_command)
		for mid in progressed:
			if MissionTracker.is_mission_complete(mid):
				_set_info_text("Mission ready to turn in! Visit the Mission Board to collect rewards.")

	# Legacy quest progression
	if not GameState.is_quest_completed("the_lost_files"):
		var state := GameState.record_quest_creature("the_lost_files", event_id)
		if bool(state.get("boss_unlocked", false)) and not bool(state.get("completed", false)):
			current_event = {}
			_set_info_text("%s Next step: use %s on Old Tanglestack." % [
				str(quest_data.get("the_lost_files", {}).get("boss_unlock_text", "Old Tanglestack is now the last problem on this trail.")),
				UI_TEXT.command("mv")
			])
		else:
			_set_info_text("The forest settles down as another misplaced creature finds its way home.")
			_pick_current_event()
	else:
		_set_info_text("The forest settles down as another misplaced creature finds its way home.")
		_pick_current_event()
	_refresh_hud()

func _on_boss_cleared(_boss_id: String) -> void:
	# Award boss XP to crafting skill and record the kill
	GameState.award_xp("crafting", BOSS_XP_AMOUNT)
	GameState.record_boss_kill("old_tanglestack")

	# Roll boss loot table
	if LootSystem.has_table("forest_boss"):
		var loot := LootSystem.roll_loot("forest_boss", GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)

	if not GameState.is_quest_completed("the_lost_files"):
		GameState.complete_quest("the_lost_files")
		GameState.save()
		_set_info_text(str(quest_data.get("the_lost_files", {}).get("completion_text", "Quest complete.")))
	else:
		_set_info_text("Old Tanglestack has been shoved into Quarantine for now. He will be back harder next time.")
	_pick_current_event()
	_refresh_hud()

func _on_modal_closed() -> void:
	_refresh_hud()

# ── Quest Chain Manager handlers ─────────────────────────────────────────────

func _notify_chain_command_use(command_name: String) -> void:
	if quest_chain_manager == null:
		return
	quest_chain_manager.record_command_use(command_name)
	# After recording, check if quest is now complete.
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
		# If there is a next quest, start it and show its start dialogue.
		var next_quest_id := str(rewards.get("next_quest", ""))
		if not next_quest_id.is_empty() and next_quest_id != "null":
			var next_quest: Dictionary = quest_chain_manager.start_next_quest()
			if not next_quest.is_empty():
				var start_dialogue := str(next_quest.get("dialogue_start", ""))
				if not start_dialogue.is_empty():
					# Defer so the completion dialogue shows first.
					call_deferred("_show_dialogue", start_dialogue, "New Quest: %s" % str(next_quest.get("title", "Quest")))
		_set_info_text("Quest complete! %s" % str(quest_data_entry.get("title", "")))
		_refresh_hud()


func _on_chain_quest_started(quest_id: String) -> void:
	_set_info_text("New quest started: %s" % str(quest_chain_manager.get_quest_by_id(quest_id).get("title", quest_id)))
	_refresh_hud()


func _on_chain_quest_completed(_quest_id: String, _rewards: Dictionary) -> void:
	# Feedback already handled in _notify_chain_command_use; this signal is
	# available for additional listeners.
	_refresh_hud()


func _on_chain_completed() -> void:
	_show_dialogue("quest_forest_intro_10_complete", "Forest Quest Chain Complete!")
	_set_info_text("You have completed the entire Home Folder Forest quest chain! Elder Owl is proud.")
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
		chain_lines.append("--- Elder Owl's Lessons: All Complete! ---")
		return chain_lines

	var current: Dictionary = quest_chain_manager.get_current_quest()
	if current.is_empty():
		return chain_lines

	var progress: Dictionary = quest_chain_manager.get_chain_progress()
	chain_lines.append("--- Elder Owl's Lessons (%d/%d) ---" % [int(progress.get("current_index", 0)) + 1, int(progress.get("total", 0))])
	chain_lines.append(str(current.get("title", "Quest")))

	var quest_id := str(current.get("id", ""))
	var objectives: Array = current.get("objectives", [])
	var stored: Variant = GameState.profile.get("quests", {}).get(quest_id, {})
	var stored_objs: Array = []
	if stored is Dictionary:
		stored_objs = stored.get("objectives", [])

	for i in objectives.size():
		var obj: Dictionary = objectives[i]
		var cur := 0
		var req := int(obj.get("count", 1))
		if i < stored_objs.size() and stored_objs[i] is Dictionary:
			cur = int(stored_objs[i].get("current", 0))
			req = int(stored_objs[i].get("required", req))
		var marker := "[Done]" if cur >= req else "[ ]"
		chain_lines.append("%s %s (%d/%d)" % [marker, str(obj.get("description", "")), cur, req])

	return chain_lines


func _folder_house_label(folder_id: String) -> String:
	match folder_id:
		"documents":
			return "Documents"
		"pictures":
			return "Pictures"
		"music":
			return "Music"
		"quarantine":
			return "Quarantine"
		_:
			return "Folder"

func _required_creature_ids() -> Array:
	var ids: Array = []
	for creature_id in quest_data.get("the_lost_files", {}).get("required_creatures", []):
		ids.append(str(creature_id))
	return ids

func _remaining_story_creatures() -> Array:
	var state := GameState.get_quest_state("the_lost_files")
	var helped: Array = state.get("creatures_helped", [])
	var remaining: Array = []
	for creature_id in _required_creature_ids():
		if not helped.has(creature_id):
			remaining.append(creature_id)
	return remaining

func _find_world_event(event_id: String) -> Dictionary:
	for event_data in world_data.get("misplaced_creatures", []):
		if str(event_data.get("id", "")) == event_id:
			return event_data.duplicate(true)
	return {}

func _can_open_creature_event() -> bool:
	if not GameState.has_flag("met_wise_old_bob"):
		return false
	if GameState.is_quest_completed("the_lost_files"):
		return true
	if GameState.is_quest_boss_unlocked("the_lost_files"):
		return false
	return not _remaining_story_creatures().is_empty()

func _can_face_boss() -> bool:
	if not GameState.has_flag("met_wise_old_bob"):
		return false
	return GameState.is_quest_boss_unlocked("the_lost_files") or GameState.is_quest_completed("the_lost_files")

func _hide_legacy_backgrounds() -> void:
	for node_name: String in ["Grass", "Meadow", "Brook", "MainTrail", "SideTrail"]:
		var node: Node = get_node_or_null(node_name)
		if node != null:
			node.visible = false


# ── Wander & Discover ────────────────────────────────────────────────────────

## Update the cached wander encounter from the hotspot manager.
## Picks the first active hotspot encounter available.
func _update_wander_encounter() -> void:
	_wander_encounter_data = {}
	_wander_hotspot_id = ""
	if hotspot_manager == null:
		return
	var active := hotspot_manager.get_active_hotspot_encounters()
	if active.is_empty():
		return
	# Pick the first active hotspot encounter.
	for hid in active.keys():
		_wander_hotspot_id = hid
		_wander_encounter_data = active[hid]
		break


## Called periodically by the refresh timer to spawn new encounters.
func _on_hotspot_refresh_timer() -> void:
	if hotspot_manager == null:
		return
	var refreshed := hotspot_manager.refresh_all_expired()
	if not refreshed.is_empty():
		_update_wander_encounter()
		_pick_current_event()
		_refresh_hud()


## Called when a wander encounter is resolved via the WanderEncounterPanel.
func _on_wander_encounter_resolved(_encounter_id: String) -> void:
	# Mark hotspot as completed so refresh timer kicks in.
	if hotspot_manager != null and not _wander_hotspot_id.is_empty():
		hotspot_manager.mark_completed(_wander_hotspot_id)

	# Quest chain progress — record the command used.
	var required_command := str(_wander_encounter_data.get("required_command", ""))
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	# Clear wander state and pick next event.
	_wander_encounter_data = {}
	_wander_hotspot_id = ""
	_update_wander_encounter()

	_set_info_text("The forest settles down as another creature finds its way home.")
	_pick_current_event()
	_refresh_hud()
