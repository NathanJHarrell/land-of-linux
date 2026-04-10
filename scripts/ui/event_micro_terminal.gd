extends Control

signal closed
signal event_resolved(event_id: String)

const UI_TEXT := preload("res://scripts/ui/ui_text.gd")

const COMMAND_TO_SKILL := {
	"pwd": "Paths",
	"ls": "Sorting",
	"cd": "Paths",
	"mv": "Moving"
}

var options: Dictionary = {}
var current_event: Dictionary = {}
var terminal_cwd := ""
var sandbox_tree: Dictionary = {}
var selected_command := ""
var resolved := false
var crate_guidance_active := false
var rng := RandomNumberGenerator.new()
var _closing := false

@onready var title_label: Label = $Dimmer/Panel/VBox/TitleLabel
@onready var prompt_label: Label = $Dimmer/Panel/VBox/PromptLabel
@onready var current_path_label: Label = $Dimmer/Panel/VBox/CurrentPathLabel
@onready var command_buttons: Container = $Dimmer/Panel/VBox/CommandButtons
@onready var quick_actions: Container = $Dimmer/Panel/VBox/QuickActions
@onready var item_actions: Container = $Dimmer/Panel/VBox/ItemActions
@onready var command_input: LineEdit = $Dimmer/Panel/VBox/CommandInput
@onready var result_label: Label = $Dimmer/Panel/VBox/ResultLabel

func configure(new_options: Dictionary) -> void:
	options = new_options.duplicate(true)
	current_event = options.get("event", {}).duplicate(true)
	if current_event.is_empty():
		var world_data: Dictionary = ModuleRegistry.get_content("core_v1", "world")
		var events: Array = world_data.get("misplaced_creatures", [])
		if not events.is_empty():
			current_event = events[0].duplicate(true)

	sandbox_tree = LinuxSim.build_event_sandbox(current_event)
	terminal_cwd = LinuxSim.format_path(str(current_event.get("terminal_cwd", "/home/<user>")))
	selected_command = ""
	resolved = false
	crate_guidance_active = false
	if is_node_ready():
		_refresh_all()

func _ready() -> void:
	rng.randomize()
	$Dimmer/Panel/VBox/ButtonRow/RunButton.pressed.connect(_on_run_button_pressed)
	$Dimmer/Panel/VBox/ButtonRow/CloseButton.pressed.connect(_on_close_button_pressed)
	_refresh_all()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _refresh_all() -> void:
	title_label.text = "Misplaced Creature Event"
	prompt_label.text = _prompt_text()
	current_path_label.text = "Current path: %s" % terminal_cwd
	_build_command_buttons()
	_build_quick_actions()
	_build_item_actions()
	if result_label.text.is_empty():
		result_label.text = _default_result_text()

func _build_command_buttons() -> void:
	for child in command_buttons.get_children():
		child.queue_free()

	for command_id in GameState.get_owned_command_tools():
		command_buttons.add_child(_make_command_button(str(command_id)))

func _make_command_button(command_id: String) -> Button:
	return UIConstants.make_command_button(command_id, _on_command_button_pressed.bind(command_id))

func _build_quick_actions() -> void:
	for child in quick_actions.get_children():
		child.queue_free()

	if crate_guidance_active:
		_add_quick_action("Guided Help", _recommended_event_command())
		return

	if selected_command == "cd" or GameState.command_has_helper_feature("cd", "sticky_quick_actions"):
		if str(current_event.get("required_command", "")) == "cd":
			_add_quick_action(_recommended_cd_label(), _recommended_event_command())
		for suggestion in LinuxSim.get_directory_suggestions(terminal_cwd, sandbox_tree, _cd_suggestion_options()):
			_add_quick_action(str(suggestion.get("label", "Path")), str(suggestion.get("command", "")))
	else:
		var hint := Label.new()
		hint.text = "Quick path helpers appear here when a command needs extra path input."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick_actions.add_child(hint)

func _build_item_actions() -> void:
	for child in item_actions.get_children():
		child.queue_free()

	var crate_count := GameState.get_item_count("quarantine_crate")
	if crate_count <= 0:
		var hint := Label.new()
		hint.text = "No Quarantine Crates ready."
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_actions.add_child(hint)
		return

	var button := Button.new()
	button.text = "Use Quarantine Crate x%d" % crate_count
	button.custom_minimum_size = Vector2(220, 0)
	button.pressed.connect(_on_quarantine_crate_pressed)
	item_actions.add_child(button)

func _add_quick_action(label_text: String, command_text: String) -> void:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(96, 0)
	button.pressed.connect(_execute_command.bind(command_text))
	quick_actions.add_child(button)

func _on_command_button_pressed(command_id: String) -> void:
	selected_command = command_id
	if command_id == "pwd" or command_id == "ls":
		_execute_command(command_id)
	else:
		result_label.text = "%s waits patiently while you choose a path helper." % str(current_event.get("name", "The creature"))
		if command_id == "cd" and GameState.command_has_helper_feature("cd", "full_path_labels"):
			result_label.text += "\nDoor helper: full Linux path labels are shown below."
		elif command_id == "cd":
			result_label.text += "\nTry the big quick action that leads to %s." % UI_TEXT.path(LinuxSim.format_path(str(current_event.get("required_destination", "/home/<user>"))))
		_build_quick_actions()

func _execute_command(command_text: String) -> void:
	if resolved:
		result_label.text = "%s is already back on track. Close the terminal and keep exploring." % str(current_event.get("name", "The creature"))
		return

	var result := LinuxSim.execute(command_text, {
		"cwd": terminal_cwd,
		"filesystem": sandbox_tree,
		"allowed_commands": GameState.profile.get("unlocked_commands", [])
	})
	sandbox_tree = result.get("filesystem", {}).duplicate(true)
	terminal_cwd = str(result.get("cwd", terminal_cwd))
	current_path_label.text = "Current path: %s" % terminal_cwd

	var helper_result_text := _result_message_from_result(result)
	if _is_success(result):
		resolved = true
		var skill_id: String = str(COMMAND_TO_SKILL.get(str(current_event.get("required_command", "pwd")), "Paths"))
		GameState.raise_skill(skill_id)
		result_label.text = str(current_event.get("success_text", "The creature cheers."))
		if not helper_result_text.is_empty():
			result_label.text += "\n" + helper_result_text
		if rng.randi_range(1, 25) == 25:
			GameState.add_purple_module(1)
			result_label.text += "\nA Purple Module drops from the event."
		if _will_unlock_boss_after_success():
			result_label.text += "\nQuest update: Old Tanglestack is now ready for %s." % UI_TEXT.command("mv")

		if not GameState.has_flag("completed_first_creature_event"):
			GameState.set_flag("completed_first_creature_event", true)
			if GameState.unlock_command("cd"):
				result_label.text += "\nWise Old Bob teaches a new command: %s and gifts the Door tool." % UI_TEXT.command("cd")

		emit_signal("event_resolved", str(current_event.get("id", "event")))
	elif result.get("ok", false):
		result_label.text = "%s reacts with a little wobble. %s\n\nWise Old Bob thinks another command might fit better." % [
			str(current_event.get("name", "The creature")),
			helper_result_text
		]
	else:
		result_label.text = "%s blinks in confusion. %s" % [str(current_event.get("name", "The creature")), helper_result_text]

	_build_quick_actions()
	_build_item_actions()

func _recommended_event_command() -> String:
	var required_command := str(current_event.get("required_command", "pwd"))
	match required_command:
		"cd":
			return "cd %s" % LinuxSim.format_path(str(current_event.get("required_destination", "/home/<user>")))
		"ls", "pwd":
			return required_command
		_:
			return required_command

func _on_quarantine_crate_pressed() -> void:
	if resolved:
		return
	if not GameState.remove_item("quarantine_crate", 1):
		result_label.text = "The inventory is out of Quarantine Crates."
		_build_item_actions()
		return

	crate_guidance_active = true
	selected_command = str(current_event.get("required_command", "pwd"))
	result_label.text = "The Quarantine Crate settles the scene. Wise Old Bob whispers: this creature needs %s." % UI_TEXT.command(selected_command)
	_build_quick_actions()
	_build_item_actions()

func _is_success(result: Dictionary) -> bool:
	if not result.get("ok", false):
		return false
	if str(result.get("command", "")) != str(current_event.get("required_command", "pwd")):
		return false

	if str(current_event.get("required_command", "")) == "cd":
		var required_destination := LinuxSim.format_path(str(current_event.get("required_destination", "/home/<user>")))
		return str(result.get("cwd", "")) == required_destination

	return true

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

func _result_message_from_result(result: Dictionary) -> String:
	var command_id := str(result.get("command", ""))
	var message := str(result.get("output", ""))

	if bool(result.get("ok", false)) and command_id == "ls":
		message = LinuxSim.describe_directory(str(result.get("target_path", terminal_cwd)), sandbox_tree, _ls_describe_options())

	if bool(result.get("ok", false)) and command_id == "pwd" and GameState.command_has_helper_feature("pwd", "path_glow"):
		message += "\nPath glow: %s" % _path_glow_text(str(result.get("cwd", terminal_cwd)))
		if GameState.command_has_helper_feature("pwd", "objective_nudge"):
			message += "\nObjective nudge: %s lives near %s." % [
				str(current_event.get("name", "This creature")),
				_event_home_path()
			]

	if bool(result.get("ok", false)) and command_id == "cd" and GameState.command_has_helper_feature("cd", "full_path_labels"):
		message += "\nDoor helper: the quick actions now show full Linux paths."

	return message.strip_edges()

func _ls_describe_options() -> Dictionary:
	return {
		"pretty_output": GameState.command_has_helper_feature("ls", "pretty_output"),
		"full_paths": GameState.command_has_helper_feature("ls", "objective_preview"),
		"objective_path": _event_home_path()
	}

func _cd_suggestion_options() -> Dictionary:
	return {
		"full_paths": GameState.command_has_helper_feature("cd", "full_path_labels"),
		"objective_path": str(current_event.get("required_destination", ""))
	}

func _event_home_path() -> String:
	return "%s/%s" % [GameState.get_player_path(), str(current_event.get("home", "Documents"))]

func _path_glow_text(path: String) -> String:
	var home_path := GameState.get_player_path()
	if path == home_path:
		return "the home trail at %s" % UI_TEXT.path(path)
	if path.begins_with("%s/" % home_path):
		var remainder := path.trim_prefix("%s/" % home_path)
		var folder_name := remainder.split("/", false)[0]
		return "the %s trail at %s" % [folder_name, UI_TEXT.path(path)]
	return UI_TEXT.path(path)

func _prompt_text() -> String:
	var creature_name := str(current_event.get("name", "A creature"))
	var home_name := str(current_event.get("home", "home"))
	var required_command := str(current_event.get("required_command", "pwd"))
	if required_command == "cd":
		return "%s is searching for %s. Use %s to guide it to %s." % [
			creature_name,
			home_name,
			UI_TEXT.command("cd"),
			UI_TEXT.path(LinuxSim.format_path(str(current_event.get("required_destination", "/home/<user>"))))
		]
	return "%s is searching for %s. Use %s to help it." % [
		creature_name,
		home_name,
		UI_TEXT.command(required_command)
	]

func _default_result_text() -> String:
	var required_command := str(current_event.get("required_command", "pwd"))
	if required_command == "cd":
		return "Child path: tap the Door icon for %s, then choose a path helper. Parent path: type %s below." % [
			UI_TEXT.command("cd"),
			UI_TEXT.command("cd") + " " + UI_TEXT.path(LinuxSim.format_path(str(current_event.get("required_destination", "/home/<user>"))))
		]
	return "Child path: tap a command icon. Parent path: type the command below."

func _recommended_cd_label() -> String:
	return "Go to %s %s" % [
		str(current_event.get("home", "home")),
		UI_TEXT.path(LinuxSim.format_path(str(current_event.get("required_destination", "/home/<user>"))))
	]

func _will_unlock_boss_after_success() -> bool:
	var helped: Array = GameState.get_quest_state("the_lost_files").get("creatures_helped", [])
	var event_id := str(current_event.get("id", ""))
	return not helped.has(event_id) and helped.size() >= 2 and not GameState.is_quest_completed("the_lost_files")
