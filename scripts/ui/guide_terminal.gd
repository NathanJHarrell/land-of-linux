extends Control

signal closed
signal command_success(result: Dictionary)

const UI_TEXT := preload("res://scripts/ui/ui_text.gd")
const TapCommandBuilderScene := preload("res://scenes/ui/tap_command_builder.tscn")

var options: Dictionary = {}
var terminal_cwd := ""
var sandbox_tree: Dictionary = {}
var selected_command := ""
var _closing := false
var _age_mode := "terminal_trainee"
var _tap_builder: Node = null

@onready var title_label: Label = $Dimmer/Panel/VBox/TitleLabel
@onready var helper_label: Label = $Dimmer/Panel/VBox/HelperLabel
@onready var current_path_label: Label = $Dimmer/Panel/VBox/CurrentPathLabel
@onready var command_buttons: Container = $Dimmer/Panel/VBox/CommandButtons
@onready var quick_actions: Container = $Dimmer/Panel/VBox/QuickActions
@onready var command_input: LineEdit = $Dimmer/Panel/VBox/CommandInput
@onready var output_label: Label = $Dimmer/Panel/VBox/OutputLabel

func configure(new_options: Dictionary) -> void:
	options = new_options.duplicate(true)
	terminal_cwd = str(options.get("cwd", GameState.get_current_directory()))
	sandbox_tree = options.get("filesystem", {}).duplicate(true)
	_age_mode = GameState.get_age_mode()
	if is_node_ready():
		_apply_age_mode()
		_refresh_all()

func _ready() -> void:
	$Dimmer/Panel/VBox/ButtonRow/RunButton.pressed.connect(_on_run_button_pressed)
	$Dimmer/Panel/VBox/ButtonRow/CloseButton.pressed.connect(_on_close_button_pressed)
	_age_mode = GameState.get_age_mode()
	_apply_age_mode()
	_refresh_all()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _apply_age_mode() -> void:
	if _age_mode == "young_explorer":
		# Hide typing-based UI elements
		command_input.visible = false
		command_buttons.visible = false
		quick_actions.visible = false
		$Dimmer/Panel/VBox/ButtonRow/RunButton.visible = false
		# Hide the labels that sit above command buttons and quick actions
		if has_node("Dimmer/Panel/VBox/ToolBeltLabel"):
			$Dimmer/Panel/VBox/ToolBeltLabel.visible = false
		if has_node("Dimmer/Panel/VBox/QuickActionsTitle"):
			$Dimmer/Panel/VBox/QuickActionsTitle.visible = false
		# Create tap builder if not present
		if _tap_builder == null:
			_tap_builder = TapCommandBuilderScene.instantiate()
			_tap_builder.command_submitted.connect(_on_tap_command_submitted)
			_tap_builder.cancelled.connect(_on_close_button_pressed)
			# Insert before OutputLabel
			var vbox := $Dimmer/Panel/VBox
			var output_idx := output_label.get_index()
			vbox.add_child(_tap_builder)
			vbox.move_child(_tap_builder, output_idx)
	else:
		# Terminal Trainee — standard typing mode
		command_input.visible = true
		command_buttons.visible = true
		quick_actions.visible = true
		$Dimmer/Panel/VBox/ButtonRow/RunButton.visible = true
		if has_node("Dimmer/Panel/VBox/ToolBeltLabel"):
			$Dimmer/Panel/VBox/ToolBeltLabel.visible = true
		if has_node("Dimmer/Panel/VBox/QuickActionsTitle"):
			$Dimmer/Panel/VBox/QuickActionsTitle.visible = true
		if _tap_builder != null:
			_tap_builder.queue_free()
			_tap_builder = null


func _on_tap_command_submitted(command_text: String) -> void:
	_execute_command(command_text)
	# Refresh the tap builder with updated context
	if _tap_builder != null:
		_tap_builder.update_context(terminal_cwd, _active_tree())
		_tap_builder.setup(
			_allowed_commands(),
			terminal_cwd,
			_active_tree()
		)


func _refresh_all() -> void:
	if terminal_cwd.is_empty():
		terminal_cwd = GameState.get_current_directory()

	title_label.text = str(options.get("title", "Guide Terminal"))
	current_path_label.text = "Current path: %s" % terminal_cwd

	if _age_mode == "young_explorer":
		helper_label.text = str(options.get("helper_text", "Tap a command to build it, then press Run!"))
		# Set up the tap builder
		if _tap_builder != null:
			_tap_builder.setup(
				_allowed_commands(),
				terminal_cwd,
				_active_tree()
			)
	else:
		helper_label.text = str(options.get("helper_text", "Tap a command icon or type a learned command. Commands keep their real Linux meaning."))
		_build_command_buttons()
		_build_quick_actions()

	if GameState.has_command("cd") and not GameState.has_flag("seen_mv_terminal_lesson"):
		GameState.set_flag("seen_mv_terminal_lesson", true)
		if GameState.unlock_command("mv"):
			output_label.text = "Wise Old Bob calibrates a stronger helper command: %s and hands over the Crate tool." % UI_TEXT.command("mv")
			if _age_mode != "young_explorer":
				_build_command_buttons()
			elif _tap_builder != null:
				_tap_builder.setup(_allowed_commands(), terminal_cwd, _active_tree())
	elif output_label.text.is_empty():
		output_label.text = _default_directory_description()

func _build_command_buttons() -> void:
	for child in command_buttons.get_children():
		child.queue_free()

	for command_id in GameState.get_owned_command_tools(_allowed_commands()):
		command_buttons.add_child(_make_command_button(str(command_id)))

func _make_command_button(command_id: String) -> Button:
	return UIConstants.make_command_button(command_id, _on_command_button_pressed.bind(command_id))

func _build_quick_actions() -> void:
	for child in quick_actions.get_children():
		child.queue_free()

	var move_suggestions: Array = options.get("suggested_moves", [])
	if selected_command == "cd" or GameState.command_has_helper_feature("cd", "sticky_quick_actions"):
		for suggestion in LinuxSim.get_directory_suggestions(terminal_cwd, _active_tree(), _cd_suggestion_options()):
			_add_quick_action(str(suggestion.get("label", "Path")), str(suggestion.get("command", "")))
	elif (selected_command == "mv" or GameState.command_has_helper_feature("mv", "sticky_quick_actions")) and not move_suggestions.is_empty():
		for move_suggestion in move_suggestions:
			_add_quick_action(_format_move_label(move_suggestion), str(move_suggestion.get("command", "")))
	else:
		var hint := Label.new()
		hint.text = "Quick actions appear here for commands that need a path."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick_actions.add_child(hint)

func _add_quick_action(label_text: String, command_text: String) -> void:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(96, 0)
	button.pressed.connect(_execute_command.bind(command_text))
	quick_actions.add_child(button)

func _allowed_commands() -> Array:
	if options.has("allowed_commands") and not options.get("allowed_commands", []).is_empty():
		return options.get("allowed_commands", [])
	return GameState.profile.get("unlocked_commands", [])

func _active_tree() -> Dictionary:
	if sandbox_tree.is_empty():
		LinuxSim.ensure_profile_filesystem()
		return GameState.get_filesystem()
	return sandbox_tree

func _on_command_button_pressed(command_id: String) -> void:
	selected_command = command_id
	if command_id == "pwd" or command_id == "ls":
		_execute_command(command_id)
	else:
		output_label.text = "Choose a path helper below or type the full command."
		var move_suggestions: Array = options.get("suggested_moves", [])
		if command_id == "mv" and GameState.command_has_helper_feature("mv", "move_preview") and not move_suggestions.is_empty():
			output_label.text += "\nMove preview: %s" % _format_move_label(move_suggestions[0])
		_build_quick_actions()

func _execute_command(command_text: String) -> void:
	var context := {
		"cwd": terminal_cwd,
		"allowed_commands": _allowed_commands(),
		"persist_state": sandbox_tree.is_empty()
	}
	if not sandbox_tree.is_empty():
		context["filesystem"] = sandbox_tree

	var result := LinuxSim.execute(command_text, context)
	terminal_cwd = str(result.get("cwd", terminal_cwd))
	if result.has("filesystem") and not sandbox_tree.is_empty():
		sandbox_tree = result.get("filesystem", {}).duplicate(true)

	current_path_label.text = "Current path: %s" % terminal_cwd
	output_label.text = _decorate_output(result)
	if _age_mode != "young_explorer":
		_build_quick_actions()

	if result.get("ok", false):
		emit_signal("command_success", result)

func _on_run_button_pressed() -> void:
	_execute_command(command_input.text)
	command_input.clear()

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

func _default_directory_description() -> String:
	return LinuxSim.describe_directory(terminal_cwd, _active_tree(), _ls_describe_options())

func _ls_describe_options() -> Dictionary:
	return {
		"pretty_output": GameState.command_has_helper_feature("ls", "pretty_output"),
		"full_paths": GameState.command_has_helper_feature("ls", "objective_preview"),
		"objective_path": str(options.get("objective_path", ""))
	}

func _cd_suggestion_options() -> Dictionary:
	return {
		"full_paths": GameState.command_has_helper_feature("cd", "full_path_labels"),
		"objective_path": str(options.get("objective_path", ""))
	}

func _format_move_label(move_suggestion: Dictionary) -> String:
	var label := str(move_suggestion.get("label", "Move"))
	if GameState.command_has_helper_feature("mv", "move_preview"):
		label += " -> %s" % str(move_suggestion.get("command", ""))
	return label

func _decorate_output(result: Dictionary) -> String:
	var command_id := str(result.get("command", ""))
	var message := str(result.get("output", ""))
	if bool(result.get("ok", false)) and command_id == "ls":
		message = LinuxSim.describe_directory(str(result.get("target_path", terminal_cwd)), _active_tree(), _ls_describe_options())

	if bool(result.get("ok", false)) and command_id == "pwd" and GameState.command_has_helper_feature("pwd", "path_glow"):
		message += "\nPath glow: %s" % _path_glow_text(str(result.get("cwd", terminal_cwd)))
		if GameState.command_has_helper_feature("pwd", "objective_nudge"):
			var hint := _objective_hint()
			if not hint.is_empty():
				message += "\nObjective nudge: %s" % hint

	if bool(result.get("ok", false)) and command_id == "mv" and GameState.command_has_helper_feature("mv", "move_preview"):
		var moved: Dictionary = result.get("moved", {})
		message += "\nMove preview: %s is now headed for %s." % [
			str(moved.get("name", "item")),
			str(moved.get("final_path", "its new path"))
		]

	return message

func _path_glow_text(path: String) -> String:
	var home_path := GameState.get_player_path()
	if path == home_path:
		return "the home trail at %s" % path
	if path.begins_with("%s/" % home_path):
		var remainder := path.trim_prefix("%s/" % home_path)
		var folder_name := remainder.split("/", false)[0]
		return "the %s house path at %s" % [folder_name, path]
	return path

func _objective_hint() -> String:
	var objective_path := str(options.get("objective_path", ""))
	if objective_path.is_empty():
		return ""
	var objective_label := str(options.get("objective_label", ""))
	if objective_label.is_empty():
		return "Try heading toward %s." % objective_path
	return "Try heading toward %s at %s." % [objective_label, objective_path]
