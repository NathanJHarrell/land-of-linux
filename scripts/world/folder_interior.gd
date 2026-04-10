extends Node2D

signal return_to_menu_requested
signal zone_gate_requested(zone_id: String)

const GUIDE_TERMINAL_PATH := "res://scenes/ui/guide_terminal.tscn"
const DIALOGUE_PANEL_PATH := "res://scenes/ui/dialogue_panel.tscn"

const INTERACTION_RANGE := 100.0

## Room dimensions in pixels (matches interior_floor.svg viewBox)
const ROOM_W := 640
const ROOM_H := 448

## Set by app_root before _ready via configure().
var folder_id := "documents"
var folder_name := "Documents"
var folder_path := ""
var npc_name := "Lily the Librarian"
var npc_portrait_path := "res://assets/world/lily_librarian.svg"
var return_zone := "home_forest"

const FOLDER_CONFIG := {
	"documents": {
		"name": "Documents",
		"npc": "Lily the Librarian",
		"portrait": "res://assets/world/lily_librarian.svg",
	},
	"pictures": {
		"name": "Pictures",
		"npc": "Picture Bird",
		"portrait": "res://assets/world/picture_bird.svg",
	},
	"music": {
		"name": "Music",
		"npc": "Song Cricket",
		"portrait": "res://assets/world/song_cricket.svg",
	},
	"quarantine": {
		"name": "Quarantine",
		"npc": "Prickle",
		"portrait": "res://assets/world/prickle.svg",
	},
}

@onready var player: CharacterBody2D = $Player
@onready var region_label: Label = $HUDLayer/HUDMargin/VBox/HeaderPanel/HeaderBox/RegionLabel
@onready var info_label: Label = $HUDLayer/HUDMargin/VBox/HeaderPanel/HeaderBox/InfoLabel
@onready var modal_layer: Control = $HUDLayer/ModalLayer
var hotspot_map: Dictionary = {}
var pending_interaction_id := ""

func configure(config_folder_id: String, config_return_zone: String) -> void:
	folder_id = config_folder_id
	return_zone = config_return_zone
	_apply_config()
	# Update labels and NPC if already in tree (called after _ready)
	if is_node_ready():
		var npc_tex: Texture2D = load(npc_portrait_path)
		if npc_tex:
			$Hotspots/NPCHotspot/Sprite.texture = npc_tex
		$Hotspots/NPCHotspot/NameLabel.text = npc_name
		region_label.text = "%s House" % folder_name
		info_label.text = "Inside the %s folder. Talk to %s or use the terminal." % [folder_name, npc_name]

func _apply_config() -> void:
	var cfg: Dictionary = FOLDER_CONFIG.get(folder_id, FOLDER_CONFIG["documents"])
	folder_name = str(cfg.get("name", "Documents"))
	npc_name = str(cfg.get("npc", "Lily the Librarian"))
	npc_portrait_path = str(cfg.get("portrait", "res://assets/world/lily_librarian.svg"))
	folder_path = "%s/%s" % [GameState.get_player_path(), folder_name]

func _ready() -> void:
	_apply_config()

	# Set camera limits to room bounds
	player.set_camera_limits(0, 0, ROOM_W, ROOM_H)

	ThemeManager.apply_to($HUDLayer/HUDMargin)
	ThemeManager.apply_to($HUDLayer/ModalLayer)

	# Set up NPC sprite
	var npc_tex: Texture2D = load(npc_portrait_path)
	if npc_tex:
		$Hotspots/NPCHotspot/Sprite.texture = npc_tex
	$Hotspots/NPCHotspot/NameLabel.text = npc_name

	hotspot_map = {
		"npc": $Hotspots/NPCHotspot,
		"terminal": $Hotspots/TerminalHotspot,
		"exit": $Hotspots/ExitHotspot,
	}

	for hotspot_id: String in hotspot_map.keys():
		var area: Area2D = hotspot_map[hotspot_id]
		area.input_event.connect(_on_hotspot_input.bind(hotspot_id))

	$HUDLayer/HUDMargin/VBox/HeaderPanel/HeaderBox/HeaderTopRow/BackButton.pressed.connect(_on_back_pressed)
	$HUDLayer/HUDMargin/VBox/HeaderPanel/HeaderBox/HeaderTopRow/MenuButton.pressed.connect(_on_menu_pressed)

	player.move_finished.connect(_on_player_move_finished)

	region_label.text = "%s House" % folder_name
	info_label.text = "Inside the %s folder. Talk to %s or use the terminal." % [folder_name, npc_name]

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
	info_label.text = "The puppy pads around inside the %s house." % folder_name

func _is_press_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if event is InputEventScreenTouch:
		return event.pressed
	return false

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
		info_label.text = "Walk closer..."
		var direction := (player.global_position - hotspot.global_position).normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.DOWN
		player.move_to(hotspot.global_position + direction * 64.0)

func _on_player_move_finished() -> void:
	if pending_interaction_id.is_empty():
		return
	var target_id := pending_interaction_id
	pending_interaction_id = ""
	_request_interaction(target_id)

func _trigger_interaction(hotspot_id: String) -> void:
	match hotspot_id:
		"npc":
			_talk_to_npc()
		"terminal":
			_open_terminal()
		"exit":
			_go_back()

func _talk_to_npc() -> void:
	info_label.text = "%s welcomes you inside the %s folder." % [npc_name, folder_name]
	var lines: Array = _build_npc_dialogue()
	var modal: Control = load(DIALOGUE_PANEL_PATH).instantiate()
	modal_layer.add_child(modal)
	if modal.has_method("configure"):
		modal.call_deferred("configure", {
			"context_id": "interior_%s" % folder_id,
			"title": "%s House" % folder_name,
			"lines": lines,
		})
	if modal.has_signal("completed"):
		modal.completed.connect(_on_dialogue_completed)

func _build_npc_dialogue() -> Array:
	match folder_id:
		"documents":
			return [
				{"speaker": "Lily the Librarian", "text": "Welcome to the Documents house! This is where important text files live."},
				{"speaker": "Lily the Librarian", "text": "In Linux, this folder is at %s. Try using [cmd]ls[/cmd] to see what's inside!" % folder_path},
				{"speaker": "Lily the Librarian", "text": "You can use [cmd]cat[/cmd] to read files, or [cmd]touch[/cmd] to create new ones."},
			]
		"pictures":
			return [
				{"speaker": "Picture Bird", "text": "Chirp! Welcome to the Pictures nest! All the image files roost here."},
				{"speaker": "Picture Bird", "text": "The real Linux path is %s. Use [cmd]ls[/cmd] to see the pictures!" % folder_path},
				{"speaker": "Picture Bird", "text": "Picture files often end in .png or .jpg. Try [cmd]ls[/cmd] to find them!"},
			]
		"music":
			return [
				{"speaker": "Song Cricket", "text": "Welcome to the Music room! Every song file finds its rhythm here."},
				{"speaker": "Song Cricket", "text": "This maps to %s in Linux. Use [cmd]ls[/cmd] to hear what's stored!" % folder_path},
				{"speaker": "Song Cricket", "text": "Music files might end in .mp3 or .wav. The terminal can show you all of them."},
			]
		"quarantine":
			return [
				{"speaker": "Prickle", "text": "Careful! This is the Quarantine zone. Suspicious files get moved here."},
				{"speaker": "Prickle", "text": "The path is %s. Old Tanglestack's leftovers sometimes end up here." % folder_path},
				{"speaker": "Prickle", "text": "Use [cmd]ls[/cmd] to check for anything strange, and [cmd]rm[/cmd] to clean up junk!"},
			]
	return [{"speaker": "Narrator", "text": "This room is quiet."}]

func _open_terminal() -> void:
	info_label.text = "The terminal hums, showing the contents of %s." % folder_path
	var modal: Control = load(GUIDE_TERMINAL_PATH).instantiate()
	modal_layer.add_child(modal)
	if modal.has_method("configure"):
		modal.call_deferred("configure", {
			"cwd": folder_path,
			"title": "%s Terminal" % folder_name,
			"helper_text": "This terminal is inside the %s folder at %s." % [folder_name, folder_path],
		})
	if modal.has_signal("closed"):
		modal.closed.connect(_on_modal_closed)
	if modal.has_signal("command_success"):
		modal.command_success.connect(_on_terminal_command_success)

func _go_back() -> void:
	info_label.text = "Heading back outside..."
	emit_signal("zone_gate_requested", return_zone)

func _on_back_pressed() -> void:
	_go_back()

func _on_menu_pressed() -> void:
	emit_signal("return_to_menu_requested")

func _on_dialogue_completed(_context_id: String) -> void:
	info_label.text = "Talk to %s again, use the terminal, or head back outside." % npc_name

func _on_modal_closed() -> void:
	pass

func _on_terminal_command_success(_result: Dictionary) -> void:
	pass
