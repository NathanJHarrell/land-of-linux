extends Control

const MAIN_MENU_SCENE := preload("res://scenes/ui/main_menu.tscn")
const PLAYER_SETUP_SCENE := preload("res://scenes/ui/player_setup.tscn")

const ZONE_PATHS := {
	"home_forest": "res://scenes/world/home_folder_forest.tscn",
	"log_swamp": "res://scenes/world/log_swamp.tscn",
	"config_castle": "res://scenes/world/config_castle.tscn",
}

const FOLDER_INTERIOR_PATH := "res://scenes/world/folder_interior.tscn"

## Interior zone IDs use "interior:<folder_id>:<return_zone>" format.
const INTERIOR_PREFIX := "interior:"

const TRANSITION_DURATION := 0.3

@onready var screen_root: Control = $ScreenRoot
@onready var transition_overlay: ColorRect = $TransitionOverlay

var current_screen: Node

func _ready() -> void:
	ModuleRegistry.reload_modules()
	show_main_menu()

func show_main_menu() -> void:
	var scene = await _swap_screen(MAIN_MENU_SCENE)
	scene.start_requested.connect(_on_start_requested)
	scene.continue_requested.connect(_on_continue_requested)

func show_player_setup() -> void:
	var scene = await _swap_screen(PLAYER_SETUP_SCENE)
	scene.back_requested.connect(show_main_menu)
	scene.setup_complete.connect(show_home_forest)

func show_home_forest() -> void:
	await show_zone("home_forest")

func show_zone(zone_id: String) -> void:
	# Handle interior zones: "interior:documents:home_forest"
	if zone_id.begins_with(INTERIOR_PREFIX):
		var parts: PackedStringArray = zone_id.split(":")
		var folder_id: String = parts[1] if parts.size() > 1 else "documents"
		var return_zone: String = parts[2] if parts.size() > 2 else "home_forest"
		await _show_interior(folder_id, return_zone)
		return

	var zone_path: String = ZONE_PATHS.get(zone_id, "")
	if zone_path.is_empty():
		push_warning("Unknown zone_id: %s" % zone_id)
		return
	var zone_scene: PackedScene = load(zone_path)
	await _show_zone(zone_scene)

func _show_interior(folder_id: String, return_zone: String) -> void:
	var zone_scene: PackedScene = load(FOLDER_INTERIOR_PATH)
	var scene: Node = await _swap_screen(zone_scene)
	if scene.has_method("configure"):
		scene.configure(folder_id, return_zone)
	scene.return_to_menu_requested.connect(show_main_menu)
	if scene.has_signal("zone_gate_requested"):
		scene.zone_gate_requested.connect(show_zone)

func _show_zone(zone_scene: PackedScene) -> void:
	var scene = await _swap_screen(zone_scene)
	scene.return_to_menu_requested.connect(show_main_menu)
	if scene.has_signal("zone_gate_requested"):
		scene.zone_gate_requested.connect(show_zone)

func _swap_screen(scene_resource: PackedScene) -> Node:
	if current_screen != null:
		transition_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		var tween := create_tween()
		tween.tween_property(transition_overlay, "color:a", 1.0, TRANSITION_DURATION)
		await tween.finished
		current_screen.queue_free()

	current_screen = scene_resource.instantiate()
	screen_root.add_child(current_screen)

	var tween2 := create_tween()
	tween2.tween_property(transition_overlay, "color:a", 0.0, TRANSITION_DURATION)
	await tween2.finished
	transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return current_screen

func _on_start_requested() -> void:
	show_player_setup()

func _on_continue_requested() -> void:
	GameState.load_from_disk()
	show_home_forest()
