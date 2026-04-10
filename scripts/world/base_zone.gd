extends Node2D
class_name BaseZone
## Base class for all zone scripts (Home Folder Forest, Log Swamp, Config Castle, etc.).
##
## Extracts the common quest/encounter/UI management logic so that each zone
## subclass only needs to provide zone-specific data: module_id, hotspot names,
## creature textures, boss scene, and layout.

signal return_to_menu_requested

# ── Common scene preloads ────────────────────────────────────────────────────
const GUIDE_TERMINAL_SCENE: PackedScene = preload("res://scenes/ui/guide_terminal.tscn")
const EVENT_TERMINAL_SCENE: PackedScene = preload("res://scenes/ui/event_micro_terminal.tscn")
const DIALOGUE_PANEL_SCENE: PackedScene = preload("res://scenes/ui/dialogue_panel.tscn")
const INVENTORY_PANEL_SCENE: PackedScene = preload("res://scenes/ui/inventory_panel.tscn")
const SKILLS_PANEL_SCENE: PackedScene = preload("res://scenes/ui/skills_panel.tscn")
const COMMAND_WORKSHOP_PANEL_SCENE: PackedScene = preload("res://scenes/ui/command_workshop_panel.tscn")
const QUEST_PANEL_SCENE: PackedScene = preload("res://scenes/ui/quest_panel.tscn")
const MISSION_BOARD_PANEL_SCENE: PackedScene = preload("res://scenes/ui/mission_board_panel.tscn")
const EXPEDITION_SELECT_SCENE: PackedScene = preload("res://scenes/ui/expedition_select_panel.tscn")
const WANDER_ENCOUNTER_SCENE: PackedScene = preload("res://scenes/ui/wander_encounter_panel.tscn")
const UI_TEXT: GDScript = preload("res://scripts/ui/ui_text.gd")
const QuestChainManagerScript: GDScript = preload("res://scripts/systems/quest_chain_manager.gd")

# ── Common constants ─────────────────────────────────────────────────────────
const INTERACTION_RANGE := 110.0
const CREATURE_XP_MIN := 15
const CREATURE_XP_MAX := 25
const BOSS_XP_AMOUNT := 50
const COMMAND_LEARN_XP := 10

# ── Exports ──────────────────────────────────────────────────────────────────
## The module ID used for content loading (e.g. "home_forest", "log_swamp").
@export var module_id: String = ""
## Optional legacy module ID for backward-compatible quest data.
@export var legacy_module_id: String = ""
## The primary quest ID for this zone (e.g. "the_lost_files").
@export var primary_quest_id: String = ""

# ── Common @onready vars ─────────────────────────────────────────────────────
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

# ── Common state vars ────────────────────────────────────────────────────────
var quest_data: Dictionary = {}
var world_data: Dictionary = {}
var dialogue_data: Dictionary = {}
var current_event: Dictionary = {}
var pending_interaction_id := ""
var panels_expanded := false
var hotspot_map: Dictionary = {}
var hotspot_titles: Dictionary = {}
var folder_house_paths: Dictionary = {}
var rng := RandomNumberGenerator.new()
var quest_chain_manager: RefCounted = null
var hotspot_manager: HotspotManager = null
var _wander_encounter_data: Dictionary = {}
var _wander_hotspot_id: String = ""
var _hotspot_refresh_timer: Timer = null


# ══════════════════════════════════════════════════════════════════════════════
#  VIRTUAL METHODS — Override in subclasses
# ══════════════════════════════════════════════════════════════════════════════

## Called after base _ready() finishes. Zone-specific setup goes here.
func _zone_ready() -> void:
	pass


## The human-readable name shown in the region label (e.g. "Home Folder Forest").
func _get_zone_display_name() -> String:
	return module_id


## The Linux path hint shown once the player reaches skill level 10+
## (e.g. "/home", "/var/log").
func _get_zone_path_hint() -> String:
	return ""


## Map of hotspot IDs to display titles (e.g. {"bob": "Wise Old Bob"}).
func _get_hotspot_titles() -> Dictionary:
	return {}


## Map of event texture IDs to Texture2D resources for creature art.
func _get_event_textures() -> Dictionary:
	return {}


## The boss encounter PackedScene for this zone, or null if none.
func _get_boss_scene() -> PackedScene:
	return null


## The display name of the zone's boss (e.g. "Old Tanglestack").
func _get_boss_name() -> String:
	return "Boss"


## Map of folder hotspot IDs to subfolder names (e.g. {"documents": "Documents"}).
func _get_folder_house_paths() -> Dictionary:
	return {}


## Return the list of skills relevant to this zone for the stats display.
## Override to show zone-specific skill sets.
func _get_zone_skills() -> Array[String]:
	return ["pathfinding", "scouting", "construction", "crafting"]


## Handle zone-specific dialogue completion logic. Return true if handled.
func _on_zone_dialogue_completed(_context_id: String) -> bool:
	return false


## Handle zone-specific hotspot interactions. Return true if handled.
func _on_zone_hotspot_triggered(_hotspot_id: String) -> bool:
	return false


## Handle zone-specific boss cleared logic. Called after base XP/loot.
func _on_zone_boss_cleared(_boss_id: String) -> void:
	pass


## Handle zone-specific creature event resolution. Called after base XP/loot.
func _on_zone_event_resolved(_event_id: String) -> void:
	pass


## Build zone-specific quest text lines. Called from _build_quest_text().
func _build_zone_quest_lines() -> Array[String]:
	return []


## Refresh zone-specific action buttons. Called from _refresh_action_buttons().
func _refresh_zone_action_buttons() -> void:
	pass


## Configure zone-specific parent helper tips. Return extra tip lines.
func _get_zone_parent_tips() -> Array[String]:
	return []


## Called when the player appearance should be applied.
func _apply_player_appearance() -> void:
	player.call("apply_fur_color", str(GameState.profile.get("fur_color", "gold")))


# ══════════════════════════════════════════════════════════════════════════════
#  READY
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	rng.randomize()
	ThemeManager.apply_to($HUDLayer/HUDMargin)
	ThemeManager.apply_to($HUDLayer/ModalLayer)
	LinuxSim.ensure_profile_filesystem()

	# Populate zone-specific data from virtual methods
	hotspot_titles = _get_hotspot_titles()
	folder_house_paths = _get_folder_house_paths()

	# ── Load module content ──────────────────────────────────────────────
	_load_module_content()

	# ── Quest Chain Manager setup ────────────────────────────────────────
	_setup_quest_chain_manager()

	# ── Wander & Discover: Hotspot Manager setup ────────────────────────
	_setup_hotspot_manager()

	# ── Hotspot input connections ────────────────────────────────────────
	for hotspot_id: String in hotspot_map.keys():
		var area: Area2D = hotspot_map[hotspot_id]
		area.input_event.connect(_on_hotspot_input.bind(str(hotspot_id)))

	# ── Button connections ───────────────────────────────────────────────
	_connect_action_buttons()

	player.move_finished.connect(_on_player_move_finished)
	GameState.profile_changed.connect(_refresh_hud)
	parent_helper.visible = false
	_apply_player_appearance()
	_pick_current_event()
	_apply_hud_mode()
	_refresh_hud()
	call_deferred("_maybe_show_arrival_intro")

	# Zone-specific setup
	_zone_ready()


func _load_module_content() -> void:
	# Load quest data — merge legacy if present
	var mod_quest_data: Variant = ModuleRegistry.get_content(module_id, "quests")
	var legacy_quest_data: Variant = null
	if not legacy_module_id.is_empty():
		legacy_quest_data = ModuleRegistry.get_content(legacy_module_id, "quests")

	if legacy_quest_data is Dictionary:
		quest_data = legacy_quest_data.duplicate(true)
	if mod_quest_data is Dictionary:
		quest_data.merge(mod_quest_data, false)

	# Load world data
	world_data = ModuleRegistry.get_content(module_id, "world")
	if world_data.is_empty() and not legacy_module_id.is_empty():
		world_data = ModuleRegistry.get_content(legacy_module_id, "world")

	# Load dialogue data — merge legacy if present
	var mod_dialogue: Variant = ModuleRegistry.get_content(module_id, "dialogue")
	var legacy_dialogue: Variant = null
	if not legacy_module_id.is_empty():
		legacy_dialogue = ModuleRegistry.get_content(legacy_module_id, "dialogue")

	if legacy_dialogue is Dictionary:
		dialogue_data = legacy_dialogue.duplicate(true)
	if mod_dialogue is Dictionary:
		dialogue_data.merge(mod_dialogue, true)


func _setup_quest_chain_manager() -> void:
	var mod_quest_data: Variant = ModuleRegistry.get_content(module_id, "quests")
	if mod_quest_data is Dictionary and mod_quest_data.has("quests"):
		quest_chain_manager = QuestChainManagerScript.new()
		quest_chain_manager.load_chain(mod_quest_data)
		quest_chain_manager.quest_started.connect(_on_chain_quest_started)
		quest_chain_manager.quest_completed.connect(_on_chain_quest_completed)
		quest_chain_manager.chain_completed.connect(_on_chain_completed)
		quest_chain_manager.objective_progressed.connect(_on_chain_objective_progressed)


func _setup_hotspot_manager() -> void:
	var encounters_data: Variant = ModuleRegistry.get_content(module_id, "encounters")
	var creatures_data: Variant = ModuleRegistry.get_content(module_id, "creatures")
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


func _connect_action_buttons() -> void:
	var action_box_path := "HUDLayer/HUDMargin/HUDVBox/BodyRow/CenterColumn/ActionPanel/ActionBox"
	var header_path := "HUDLayer/HUDMargin/HUDVBox/HeaderPanel/HeaderBox/HeaderTopRow"

	var action_box: Node = get_node(action_box_path)
	var header_row: Node = get_node(header_path)

	# Action box buttons — connect only if they exist
	_connect_if_exists(action_box, "TalkButton", _on_talk_button_pressed)
	_connect_if_exists(action_box, "GuideTerminalButton", _on_guide_terminal_button_pressed)
	_connect_if_exists(action_box, "CreatureButton", _on_creature_button_pressed)
	_connect_if_exists(action_box, "BossButton", _on_boss_button_pressed)
	_connect_if_exists(action_box, "WorkshopButton", _on_workshop_button_pressed)
	_connect_if_exists(action_box, "QuestButton", _on_quest_button_pressed)
	_connect_if_exists(action_box, "MissionBoardButton", _on_mission_board_button_pressed)
	_connect_if_exists(action_box, "ExpeditionButton", _on_expedition_button_pressed)
	_connect_if_exists(action_box, "InventoryButton", _on_inventory_button_pressed)
	_connect_if_exists(action_box, "SkillsButton", _on_skills_button_pressed)
	_connect_if_exists(action_box, "SaveButton", _on_save_button_pressed)
	_connect_if_exists(action_box, "ParentHelperButton", _on_parent_helper_button_pressed)
	_connect_if_exists(action_box, "MenuButton", _on_menu_button_pressed)

	# Header row buttons
	_connect_if_exists(header_row, "TogglePanelsButton", _on_toggle_panels_button_pressed)
	_connect_if_exists(header_row, "QuestsMiniButton", _on_quest_button_pressed)
	_connect_if_exists(header_row, "InventoryMiniButton", _on_inventory_button_pressed)
	_connect_if_exists(header_row, "SkillsMiniButton", _on_skills_button_pressed)
	_connect_if_exists(header_row, "SaveMiniButton", _on_save_button_pressed)
	_connect_if_exists(header_row, "MenuMiniButton", _on_menu_button_pressed)


func _connect_if_exists(parent_node: Node, button_name: String, callback: Callable) -> void:
	var btn: Node = parent_node.get_node_or_null(button_name)
	if btn != null and btn is Button:
		btn.pressed.connect(callback)


# ══════════════════════════════════════════════════════════════════════════════
#  HUD
# ══════════════════════════════════════════════════════════════════════════════

func _refresh_hud() -> void:
	# Region label with progressive reveal
	var region_text: String = _get_zone_display_name()
	var max_skill := _get_max_zone_skill_level()
	var path_hint: String = _get_zone_path_hint()
	if max_skill >= 10 and not path_hint.is_empty():
		region_text += "  (%s)" % path_hint
	region_label.text = region_text

	path_label.text = "Current path: %s" % GameState.get_current_directory()
	quest_label.text = _build_quest_text()

	# Stats display
	var stage: String = GameState.get_growth_stage().replace("_", " ").capitalize()
	var skill_parts: Array[String] = []
	for skill_name: String in _get_zone_skills():
		skill_parts.append("%s %d" % [skill_name.capitalize(), GameState.get_skill_level(skill_name)])
	stats_label.text = "Growth: %s (Total Lv %d)\n%s\nCommands: %s" % [
		stage,
		GameState.get_total_level(),
		" | ".join(skill_parts),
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
	for command_id: Variant in GameState.profile.get("unlocked_commands", []):
		labels.append(str(command_id))
	return labels


func _get_max_zone_skill_level() -> int:
	var max_level := 0
	for skill_name: String in _get_zone_skills():
		var level: int = GameState.get_skill_level(skill_name)
		if level > max_level:
			max_level = level
	return max_level


func _refresh_action_buttons() -> void:
	guide_terminal_button.disabled = not GameState.has_flag("met_wise_old_bob")
	guide_terminal_button.text = "Open Guide Terminal" if not guide_terminal_button.disabled else "Guide Terminal Locked"

	creature_button.disabled = not _can_open_creature_event()
	creature_button.text = "Help Current Creature"
	if not primary_quest_id.is_empty():
		if GameState.is_quest_boss_unlocked(primary_quest_id) and not GameState.is_quest_completed(primary_quest_id):
			creature_button.text = "Creature Tasks Complete"

	boss_button.disabled = not _can_face_boss()
	boss_button.text = "Face %s" % _get_boss_name() if not boss_button.disabled else "Boss Locked"

	if not primary_quest_id.is_empty():
		workshop_button.disabled = not GameState.is_workshop_unlocked(primary_quest_id)
	else:
		workshop_button.disabled = true
	workshop_button.text = "Open Command Workshop" if not workshop_button.disabled else "Command Workshop Locked"

	mission_board_button.disabled = not GameState.has_flag("met_wise_old_bob")
	mission_board_button.text = "Mission Board" if not mission_board_button.disabled else "Mission Board Locked"

	expedition_button.disabled = not GameState.has_flag("met_wise_old_bob")
	expedition_button.text = "Expeditions" if not expedition_button.disabled else "Expeditions Locked"

	quest_button.disabled = false
	quest_button.text = "Open Quest Journal"

	_refresh_zone_action_buttons()


func _configure_parent_helper() -> void:
	var quest: Dictionary = quest_data.get(primary_quest_id, {}) if not primary_quest_id.is_empty() else {}
	var tips: Array = quest.get("parent_helper", []).duplicate()
	if not primary_quest_id.is_empty():
		tips.append("Quest state: %s" % GameState.get_quest_status(primary_quest_id))
	if not current_event.is_empty():
		tips.append("Current creature: %s needs %s near %s." % [
			str(current_event.get("name", "Creature")),
			UI_TEXT.command(str(current_event.get("required_command", "pwd"))),
			UI_TEXT.path(LinuxSim.format_path(str(current_event.get("terminal_cwd", "/home/<user>"))))
		])
	tips.append_array(_get_zone_parent_tips())
	parent_helper.call("configure", GameState.get_current_directory(), GameState.profile.get("unlocked_commands", []), tips)


# ══════════════════════════════════════════════════════════════════════════════
#  QUEST TEXT
# ══════════════════════════════════════════════════════════════════════════════

func _build_quest_text() -> String:
	var lines: Array[String] = []

	if not primary_quest_id.is_empty():
		var quest: Dictionary = quest_data.get(primary_quest_id, {})
		var state: Dictionary = GameState.get_quest_state(primary_quest_id)
		var helped: Array = state.get("creatures_helped", [])
		var required: Array = _required_creature_ids()
		lines.append(str(quest.get("summary", "Help the creatures in this zone.")))

		match str(state.get("status", "not_started")):
			"not_started":
				lines.append("Next: Meet Wise Old Bob.")
			"in_progress":
				lines.append("Creatures helped: %d/%d" % [helped.size(), required.size()])
				for creature_id: Variant in required:
					var event_data: Dictionary = _find_world_event(str(creature_id))
					var marker: String = "[Done]" if helped.has(creature_id) else "[ ]"
					lines.append("%s %s" % [marker, str(event_data.get("name", creature_id))])
			"boss_ready":
				lines.append(str(quest.get("boss_unlock_text", "The boss path is open.")))
				lines.append("Next: Face %s." % _get_boss_name())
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

	# Zone-specific quest lines
	lines.append_array(_build_zone_quest_lines())

	# Chain quest progress
	lines.append_array(_build_chain_quest_lines())

	return "\n".join(lines)


# ══════════════════════════════════════════════════════════════════════════════
#  CREATURE EVENTS
# ══════════════════════════════════════════════════════════════════════════════

func _pick_current_event() -> void:
	if primary_quest_id.is_empty():
		_update_wander_encounter()
		if not _wander_encounter_data.is_empty():
			current_event = _wander_encounter_data.duplicate(true)
			if not current_event.has("name") and current_event.has("creature_name"):
				current_event["name"] = current_event["creature_name"]
			_update_event_art()
		else:
			current_event = {}
		return

	var state: Dictionary = GameState.get_quest_state(primary_quest_id)
	var helped: Array = state.get("creatures_helped", [])
	var events: Array = world_data.get("misplaced_creatures", [])

	if not bool(state.get("completed", false)):
		if bool(state.get("boss_unlocked", false)):
			current_event = {}
			return
		for creature_id: Variant in _required_creature_ids():
			if helped.has(creature_id):
				continue
			var event_data: Dictionary = _find_world_event(str(creature_id))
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
		current_event = _wander_encounter_data.duplicate(true)
		if not current_event.has("name") and current_event.has("creature_name"):
			current_event["name"] = current_event["creature_name"]
		_update_event_art()
		return

	var available: Array = []
	for event_data: Variant in events:
		if event_data is Dictionary and GameState.has_command(str(event_data.get("required_command", "pwd"))):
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
	var event_textures: Dictionary = _get_event_textures()
	var event_id: String = str(current_event.get("id", ""))
	if event_sprite != null:
		if not event_textures.is_empty() and event_textures.has(event_id):
			event_sprite.texture = event_textures[event_id]
		elif not event_textures.is_empty():
			event_sprite.texture = event_textures.values()[0]
	event_name_label.text = "%s\nNeeds %s" % [display_name, str(current_event.get("required_command", "pwd"))]


# ══════════════════════════════════════════════════════════════════════════════
#  INTERACTIONS & INPUT
# ══════════════════════════════════════════════════════════════════════════════

func _maybe_show_arrival_intro() -> void:
	if GameState.has_flag("seen_arrival_intro"):
		return
	_show_dialogue("arrival_intro", "A Strange Arrival")


func _show_dialogue(dialogue_key: String, title: String = "Story") -> void:
	var lines: Array = dialogue_data.get(dialogue_key, [])
	if lines.is_empty():
		return
	var modal: Control = DIALOGUE_PANEL_SCENE.instantiate()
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
	# Let the zone subclass handle it first
	if _on_zone_hotspot_triggered(hotspot_id):
		return

	# Default hotspot handling
	match hotspot_id:
		"bob":
			_on_talk_button_pressed()
		"guide_terminal":
			_on_guide_terminal_button_pressed()
		"creature_event":
			_on_creature_button_pressed()
		"boss":
			_on_boss_button_pressed()
		_:
			# Check if it is a folder house
			if folder_house_paths.has(hotspot_id):
				_open_folder_house_terminal(hotspot_id)
			else:
				_set_info_text("%s is locked for this module." % str(hotspot_titles.get(hotspot_id, "That route")))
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
	_set_info_text("The puppy pads through %s." % _get_zone_display_name())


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


# ══════════════════════════════════════════════════════════════════════════════
#  BUTTON HANDLERS
# ══════════════════════════════════════════════════════════════════════════════

func _on_talk_button_pressed() -> void:
	var dialogue_key := "wise_old_bob_repeat"
	if not GameState.has_flag("met_wise_old_bob"):
		dialogue_key = "wise_old_bob_intro"
	elif not primary_quest_id.is_empty() and GameState.is_quest_completed(primary_quest_id):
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
	var modal: Control = GUIDE_TERMINAL_SCENE.instantiate()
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
		if not primary_quest_id.is_empty() and GameState.is_quest_boss_unlocked(primary_quest_id) and not GameState.is_quest_completed(primary_quest_id):
			_set_info_text(str(quest_data.get(primary_quest_id, {}).get("boss_unlock_text", "%s is the next problem to solve." % _get_boss_name())))
		else:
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
			UI_TEXT.command(str(_wander_encounter_data.get("required_command", "pwd")))
		])
		var wander_modal: Control = WANDER_ENCOUNTER_SCENE.instantiate()
		_open_modal(wander_modal, {
			"encounter_data": _wander_encounter_data
		})
		return

	_set_info_text("%s needs help getting back to %s with %s." % [
		str(current_event.get("name", "A creature")),
		str(current_event.get("home", "home")),
		UI_TEXT.command(str(current_event.get("required_command", "pwd")))
	])
	var modal: Control = EVENT_TERMINAL_SCENE.instantiate()
	_open_modal(modal, {
		"event": current_event
	})


func _on_boss_button_pressed() -> void:
	if not _can_face_boss():
		var remaining: Array = _remaining_story_creatures()
		_set_info_text("%s is still out of reach. Remaining creature tasks: %d." % [_get_boss_name(), remaining.size()])
		return
	_set_info_text("%s blocks the path ahead." % _get_boss_name())
	var boss_scene: PackedScene = _get_boss_scene()
	if boss_scene == null:
		_set_info_text("No boss encounter is configured for this zone.")
		return
	var modal: Control = boss_scene.instantiate()
	_open_modal(modal, {
		"boss": world_data.get("boss_preview", {})
	})


func _on_workshop_button_pressed() -> void:
	if not primary_quest_id.is_empty() and not GameState.is_workshop_unlocked(primary_quest_id):
		_set_info_text("The Command Workshop unlocks after finishing the zone quest.")
		return
	_set_info_text("Wise Old Bob opens the Command Workshop. This is where helper rarities improve.")
	var modal: Control = COMMAND_WORKSHOP_PANEL_SCENE.instantiate()
	_open_modal(modal, {})


func _on_mission_board_button_pressed() -> void:
	if not GameState.has_flag("met_wise_old_bob"):
		_set_info_text("Meet Wise Old Bob before visiting the Mission Board.")
		return
	_set_info_text("Taskmaster Chip opens the Mission Board. Pick a repeatable task for bonus XP and loot.")
	var modal: Control = MISSION_BOARD_PANEL_SCENE.instantiate()
	_open_modal(modal, { "module_id": module_id })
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
	_set_info_text("Choose an expedition to explore deeper into the zone.")
	var encounters_data: Variant = ModuleRegistry.get_content(module_id, "encounters")
	var modal: Control = EXPEDITION_SELECT_SCENE.instantiate()
	_open_modal(modal, {
		"module_id": module_id,
		"encounters_data": encounters_data
	})
	if modal.has_signal("expedition_completed"):
		modal.expedition_completed.connect(_on_expedition_completed)


func _on_expedition_completed(_expedition_id: String) -> void:
	_set_info_text("Expedition complete! Your pack is heavier with new loot.")
	_refresh_hud()


func _on_quest_button_pressed() -> void:
	_set_info_text("The quest journal opens with the current task, progress, and next step.")
	var modal: Control = QUEST_PANEL_SCENE.instantiate()
	_open_modal(modal, {
		"current_event": current_event
	})


func _open_folder_house_terminal(folder_id: String) -> void:
	var folder_name: String = str(folder_house_paths.get(folder_id, ""))
	if folder_name.is_empty():
		return

	var target_path: String = "%s/%s" % [GameState.get_player_path(), folder_name]
	_set_info_text("%s opens onto the real Linux path %s." % [_folder_house_label(folder_id), target_path])

	var modal: Control = GUIDE_TERMINAL_SCENE.instantiate()
	_open_modal(modal, {
		"cwd": target_path,
		"title": "%s House" % _folder_house_label(folder_id),
		"helper_text": "This house matches the real Linux folder %s. Tap an icon or type a learned command to explore it." % target_path
	})


func _on_save_button_pressed() -> void:
	GameState.save()
	_set_info_text("Progress saved. Browser builds will store this in the local save path.")


func _on_inventory_button_pressed() -> void:
	_set_info_text("The puppy checks his pack. The Compass lives in the inventory now.")
	var modal: Control = INVENTORY_PANEL_SCENE.instantiate()
	_open_modal(modal, {})


func _on_skills_button_pressed() -> void:
	_set_info_text("The skill journal opens so you can check current levels.")
	var modal: Control = SKILLS_PANEL_SCENE.instantiate()
	_open_modal(modal, {})


func _on_parent_helper_button_pressed() -> void:
	parent_helper.visible = not parent_helper.visible
	_set_info_text("Parent Helper %s." % ("opened" if parent_helper.visible else "hidden"))


func _on_toggle_panels_button_pressed() -> void:
	panels_expanded = not panels_expanded
	_apply_hud_mode()


func _on_menu_button_pressed() -> void:
	emit_signal("return_to_menu_requested")


# ══════════════════════════════════════════════════════════════════════════════
#  EVENT RESOLUTION CALLBACKS
# ══════════════════════════════════════════════════════════════════════════════

func _on_dialogue_completed(context_id: String) -> void:
	# Let zone subclass handle first
	if _on_zone_dialogue_completed(context_id):
		_refresh_hud()
		return

	match context_id:
		"arrival_intro":
			GameState.set_flag("seen_arrival_intro", true)
			_set_info_text("Click the ground to walk. Click Wise Old Bob when you want your first lesson.")
		"wise_old_bob_intro":
			if not GameState.has_flag("met_wise_old_bob"):
				GameState.set_flag("met_wise_old_bob", true)
				if not primary_quest_id.is_empty():
					GameState.start_quest(primary_quest_id)
				if GameState.unlock_command("ls"):
					_set_info_text("Wise Old Bob teaches a new command: %s and hands over the Lantern tool." % UI_TEXT.command("ls"))
					var skill_for_ls: String = ThemeManager.get_command_skill("ls")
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
	var resolved_event: Dictionary = current_event
	if resolved_event.is_empty():
		resolved_event = _find_world_event(event_id)
	var required_command: String = str(resolved_event.get("required_command", ""))
	if not required_command.is_empty():
		var skill_id: String = ThemeManager.get_command_skill(required_command)
		if not skill_id.is_empty():
			var xp_amount: int = rng.randi_range(CREATURE_XP_MIN, CREATURE_XP_MAX)
			GameState.award_xp(skill_id, xp_amount)

	# Roll loot from the creature encounter's loot table if present
	var loot_table_id: String = str(resolved_event.get("loot_table", ""))
	if loot_table_id.is_empty():
		loot_table_id = "forest_common"
	_roll_loot(loot_table_id)

	# Quest chain progress
	if not required_command.is_empty():
		_notify_chain_command_use(required_command)

	# Mission board progress
	if not required_command.is_empty():
		var progressed: Array = MissionTracker.check_encounter_progress(required_command)
		for mid: Variant in progressed:
			if MissionTracker.is_mission_complete(str(mid)):
				_set_info_text("Mission ready to turn in! Visit the Mission Board to collect rewards.")

	# Zone-specific event resolution
	_on_zone_event_resolved(event_id)

	# Legacy quest progression
	if not primary_quest_id.is_empty() and not GameState.is_quest_completed(primary_quest_id):
		var state: Dictionary = GameState.record_quest_creature(primary_quest_id, event_id)
		if bool(state.get("boss_unlocked", false)) and not bool(state.get("completed", false)):
			current_event = {}
			_set_info_text("%s Next step: face %s." % [
				str(quest_data.get(primary_quest_id, {}).get("boss_unlock_text", "The boss path is now open.")),
				_get_boss_name()
			])
		else:
			_set_info_text("The area settles down as another misplaced creature finds its way home.")
			_pick_current_event()
	else:
		_set_info_text("The area settles down as another misplaced creature finds its way home.")
		_pick_current_event()
	_refresh_hud()


func _on_boss_cleared(_boss_id: String) -> void:
	# Award boss XP to crafting skill and record the kill
	GameState.award_xp("crafting", BOSS_XP_AMOUNT)
	GameState.record_boss_kill(str(_boss_id))

	# Roll boss loot table
	_roll_loot("forest_boss")

	# Zone-specific boss logic
	_on_zone_boss_cleared(_boss_id)

	if not primary_quest_id.is_empty() and not GameState.is_quest_completed(primary_quest_id):
		GameState.complete_quest(primary_quest_id)
		GameState.save()
		_set_info_text(str(quest_data.get(primary_quest_id, {}).get("completion_text", "Quest complete.")))
	else:
		_set_info_text("%s has been defeated for now. It will return harder next time." % _get_boss_name())
	_pick_current_event()
	_refresh_hud()


func _on_modal_closed() -> void:
	_refresh_hud()


# ══════════════════════════════════════════════════════════════════════════════
#  QUEST CHAIN MANAGER
# ══════════════════════════════════════════════════════════════════════════════

func _notify_chain_command_use(command_name: String) -> void:
	if quest_chain_manager == null:
		return
	quest_chain_manager.record_command_use(command_name)
	var status: Dictionary = quest_chain_manager.check_quest_completion()
	if bool(status.get("complete", false)):
		var quest_id: String = str(status.get("quest_id", ""))
		var quest_data_entry: Dictionary = quest_chain_manager.get_quest_by_id(quest_id)
		var rewards: Dictionary = quest_chain_manager.complete_current_quest()
		var dialogue_key: String = str(quest_data_entry.get("dialogue_complete", ""))
		if not dialogue_key.is_empty():
			_show_dialogue(dialogue_key, "Quest Complete: %s" % str(quest_data_entry.get("title", "Quest")))
		var items: Array = rewards.get("items", [])
		if not items.is_empty():
			FeedbackManager.show_loot_drop(items)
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
	_show_dialogue("quest_chain_complete", "Quest Chain Complete!")
	_set_info_text("You have completed the entire quest chain for %s!" % _get_zone_display_name())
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
		chain_lines.append("--- Quest Chain: All Complete! ---")
		return chain_lines

	var current: Dictionary = quest_chain_manager.get_current_quest()
	if current.is_empty():
		return chain_lines

	var progress: Dictionary = quest_chain_manager.get_chain_progress()
	chain_lines.append("--- Quest Chain (%d/%d) ---" % [int(progress.get("current_index", 0)) + 1, int(progress.get("total", 0))])
	chain_lines.append(str(current.get("title", "Quest")))

	var chain_quest_id: String = str(current.get("id", ""))
	var objectives: Array = current.get("objectives", [])
	var stored: Variant = GameState.profile.get("quests", {}).get(chain_quest_id, {})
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


# ══════════════════════════════════════════════════════════════════════════════
#  HELPER METHODS
# ══════════════════════════════════════════════════════════════════════════════

func _folder_house_label(folder_id: String) -> String:
	var folder_name: String = str(folder_house_paths.get(folder_id, ""))
	if not folder_name.is_empty():
		return folder_name
	return "Folder"


func _required_creature_ids() -> Array:
	if primary_quest_id.is_empty():
		return []
	var ids: Array = []
	for creature_id: Variant in quest_data.get(primary_quest_id, {}).get("required_creatures", []):
		ids.append(str(creature_id))
	return ids


func _remaining_story_creatures() -> Array:
	if primary_quest_id.is_empty():
		return []
	var state: Dictionary = GameState.get_quest_state(primary_quest_id)
	var helped: Array = state.get("creatures_helped", [])
	var remaining: Array = []
	for creature_id: Variant in _required_creature_ids():
		if not helped.has(creature_id):
			remaining.append(creature_id)
	return remaining


func _find_world_event(event_id: String) -> Dictionary:
	for event_data: Variant in world_data.get("misplaced_creatures", []):
		if event_data is Dictionary and str(event_data.get("id", "")) == event_id:
			return event_data.duplicate(true)
	return {}


func _can_open_creature_event() -> bool:
	if not GameState.has_flag("met_wise_old_bob"):
		return false
	if not primary_quest_id.is_empty() and GameState.is_quest_completed(primary_quest_id):
		return true
	if not primary_quest_id.is_empty() and GameState.is_quest_boss_unlocked(primary_quest_id):
		return false
	return not _remaining_story_creatures().is_empty()


func _can_face_boss() -> bool:
	if not GameState.has_flag("met_wise_old_bob"):
		return false
	if primary_quest_id.is_empty():
		return false
	return GameState.is_quest_boss_unlocked(primary_quest_id) or GameState.is_quest_completed(primary_quest_id)


## Roll loot from a loot table and show feedback if anything drops.
func _roll_loot(loot_table_id: String) -> void:
	if LootSystem.has_table(loot_table_id):
		var loot: Array = LootSystem.roll_loot(loot_table_id, GameState.get_growth_stage())
		if not loot.is_empty():
			FeedbackManager.show_loot_drop(loot)


## Award XP to the skill mapped to a command via ThemeManager.
func _award_command_xp(command_name: String, xp_min: int = CREATURE_XP_MIN, xp_max: int = CREATURE_XP_MAX) -> void:
	var skill_id: String = ThemeManager.get_command_skill(command_name)
	if not skill_id.is_empty():
		var xp_amount: int = rng.randi_range(xp_min, xp_max)
		GameState.award_xp(skill_id, xp_amount)


# ── Wander & Discover ────────────────────────────────────────────────────────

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

	_set_info_text("The area settles down as another creature finds its way home.")
	_pick_current_event()
	_refresh_hud()
