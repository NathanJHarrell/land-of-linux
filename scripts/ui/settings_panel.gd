extends Control

## Settings panel — modal overlay for game settings, online toggle, and save management.

signal closed

var _closing: bool = false

@onready var age_mode_button: Button = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/AgeModeRow/AgeModeButton
@onready var online_toggle: CheckButton = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/OnlineRow/OnlineToggle
@onready var puppy_name_edit: LineEdit = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/NameRow/PuppyNameEdit
@onready var name_apply_button: Button = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/NameRow/NameApplyButton
@onready var export_button: Button = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/SaveRow/ExportButton
@onready var import_button: Button = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/SaveRow/ImportButton
@onready var status_label: Label = $Dimmer/Panel/VBox/SettingsScroll/SettingsVBox/StatusLabel
@onready var close_button: Button = $Dimmer/Panel/VBox/CloseButton


# ══════════════════════════════════════════════════════════════════════════════
#  LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func configure(_options: Dictionary = {}) -> void:
	if is_node_ready():
		_refresh()


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	age_mode_button.pressed.connect(_on_age_mode_pressed)
	online_toggle.toggled.connect(_on_online_toggled)
	name_apply_button.pressed.connect(_on_name_apply_pressed)
	export_button.pressed.connect(_on_export_pressed)
	import_button.pressed.connect(_on_import_pressed)

	_refresh()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)


func _refresh() -> void:
	# Age mode
	var age_mode: String = GameState.get_age_mode()
	age_mode_button.text = "Young Explorer" if age_mode == "young_explorer" else "Terminal Trainee"

	# Online toggle
	online_toggle.button_pressed = bool(GameState.get_setting("leaderboard_opt_in", false))

	# Puppy name
	puppy_name_edit.text = str(GameState.profile.get("player_name", "Pup"))
	puppy_name_edit.placeholder_text = "Puppy name..."

	status_label.text = ""


# ══════════════════════════════════════════════════════════════════════════════
#  HANDLERS
# ══════════════════════════════════════════════════════════════════════════════

func _on_age_mode_pressed() -> void:
	var current: String = GameState.get_age_mode()
	var new_mode: String = "terminal_trainee" if current == "young_explorer" else "young_explorer"
	GameState.set_age_mode(new_mode)
	age_mode_button.text = "Young Explorer" if new_mode == "young_explorer" else "Terminal Trainee"
	status_label.text = "Age mode set to: %s" % age_mode_button.text


func _on_online_toggled(enabled: bool) -> void:
	OnlineService.set_online_enabled(enabled)
	if enabled:
		status_label.text = "Online leaderboard enabled."
	else:
		status_label.text = "Online leaderboard disabled."


func _on_name_apply_pressed() -> void:
	var new_name: String = puppy_name_edit.text.strip_edges()
	if new_name.is_empty():
		status_label.text = "Name cannot be empty."
		return
	GameState.profile["player_name"] = new_name
	GameState.profile["linux_username"] = GameState.preview_username(new_name)
	GameState.save()
	GameState.profile_changed.emit()
	status_label.text = "Name updated to: %s" % new_name


func _on_export_pressed() -> void:
	var json_str: String = GameState.export_save()
	DisplayServer.clipboard_set(json_str)
	status_label.text = "Save data copied to clipboard! (%d bytes)" % json_str.length()


func _on_import_pressed() -> void:
	var clipboard: String = DisplayServer.clipboard_get()
	if clipboard.is_empty():
		status_label.text = "Clipboard is empty. Copy a save JSON first."
		return
	var success: bool = GameState.import_save(clipboard)
	if success:
		status_label.text = "Save imported successfully!"
		_refresh()
	else:
		status_label.text = "Import failed. Invalid save data in clipboard."


# ══════════════════════════════════════════════════════════════════════════════
#  CLOSE / INPUT
# ══════════════════════════════════════════════════════════════════════════════

func _on_close_pressed() -> void:
	if _closing:
		return
	_closing = true
	ModalAnimator.animate_close($Dimmer, $Dimmer/Panel, func() -> void:
		closed.emit()
		queue_free()
	)


func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
