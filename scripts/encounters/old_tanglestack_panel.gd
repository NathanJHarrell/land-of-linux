extends Control

signal closed
signal boss_cleared(boss_id: String)

const UI_TEXT := preload("res://scripts/ui/ui_text.gd")

var boss_data: Dictionary = {}
var sandbox_tree: Dictionary = {}
var terminal_cwd := ""
var selected_command := ""
var cleared := false
var subdued := false
var _closing := false

@onready var title_label: Label = $Dimmer/Panel/VBox/TitleLabel
@onready var description_label: Label = $Dimmer/Panel/VBox/DescriptionLabel
@onready var current_path_label: Label = $Dimmer/Panel/VBox/CurrentPathLabel
@onready var command_buttons: Container = $Dimmer/Panel/VBox/CommandButtons
@onready var quick_actions: Container = $Dimmer/Panel/VBox/QuickActions
@onready var item_actions: Container = $Dimmer/Panel/VBox/ItemActions
@onready var command_input: LineEdit = $Dimmer/Panel/VBox/CommandInput
@onready var output_label: Label = $Dimmer/Panel/VBox/OutputLabel
@onready var reward_label: Label = $Dimmer/Panel/VBox/RewardLabel

func configure(options: Dictionary) -> void:
	boss_data = options.get("boss", {}).duplicate(true)
	if boss_data.is_empty():
		var world_data: Dictionary = ModuleRegistry.get_content("core_v1", "world")
		boss_data = world_data.get("boss_preview", {}).duplicate(true)

	sandbox_tree = LinuxSim.build_tanglestack_sandbox()
	terminal_cwd = LinuxSim.format_path(str(boss_data.get("source_path", "/home/<user>/TanglestackLair/OldTanglestack")).get_base_dir())
	selected_command = ""
	cleared = false
	subdued = false
	if is_node_ready():
		_refresh_all()

func _ready() -> void:
	$Dimmer/Panel/VBox/ButtonRow/RunButton.pressed.connect(_on_run_button_pressed)
	$Dimmer/Panel/VBox/ButtonRow/CloseButton.pressed.connect(_on_close_button_pressed)
	_refresh_all()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _refresh_all() -> void:
	if boss_data.is_empty():
		var world_data: Dictionary = ModuleRegistry.get_content("core_v1", "world")
		boss_data = world_data.get("boss_preview", {}).duplicate(true)
		sandbox_tree = LinuxSim.build_tanglestack_sandbox()
		terminal_cwd = LinuxSim.format_path(str(boss_data.get("source_path", "/home/<user>/TanglestackLair/OldTanglestack")).get_base_dir())

	title_label.text = str(boss_data.get("name", "Old Tanglestack"))
	description_label.text = "Old Tanglestack keeps stuffing creatures into the wrong folders. Use a real %s command to send him into Quarantine." % UI_TEXT.command("mv")
	current_path_label.text = "Current path: %s" % terminal_cwd
	reward_label.text = "Tanglestack Tokens: %d | Guaranteed reward: 1 token" % GameState.get_boss_token_count("old_tanglestack")
	_build_command_buttons()
	_build_quick_actions()
	_build_item_actions()
	if output_label.text.is_empty():
		output_label.text = "Wise Old Bob: This is a recurring containment battle. Try %s when you are ready." % UI_TEXT.command("mv")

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

	if selected_command == "mv" or subdued or GameState.command_has_helper_feature("mv", "sticky_quick_actions"):
		var quick_button := Button.new()
		quick_button.text = _move_shortcut_label()
		quick_button.custom_minimum_size = Vector2(170, 0)
		quick_button.pressed.connect(_execute_command.bind(_recommended_move_command()))
		quick_actions.add_child(quick_button)
	else:
		var hint := Label.new()
		hint.text = "Select mv to reveal a child-friendly shortcut, or type the full command yourself."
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

func _recommended_move_command() -> String:
	var source_path := LinuxSim.format_path(str(boss_data.get("source_path", "/home/<user>/TanglestackLair/OldTanglestack")))
	var destination_path := LinuxSim.format_path(str(boss_data.get("destination_path", "/home/<user>/Quarantine")))
	return "mv %s %s" % [source_path, destination_path]

func _on_command_button_pressed(command_id: String) -> void:
	selected_command = command_id
	if command_id == "pwd" or command_id == "ls":
		_execute_command(command_id)
	else:
		output_label.text = "Wise Old Bob: Choose a shortcut below or type the full command."
		if command_id == "mv" and GameState.command_has_helper_feature("mv", "move_preview"):
			output_label.text += "\nMove preview: %s" % _recommended_move_command()
		_build_quick_actions()

func _execute_command(command_text: String) -> void:
	var result := LinuxSim.execute(command_text, {
		"cwd": terminal_cwd,
		"filesystem": sandbox_tree,
		"allowed_commands": GameState.profile.get("unlocked_commands", [])
	})
	sandbox_tree = result.get("filesystem", {}).duplicate(true)
	terminal_cwd = str(result.get("cwd", terminal_cwd))
	current_path_label.text = "Current path: %s" % terminal_cwd

	var helper_result_text := _result_message_from_result(result)
	if _is_success(result) and not cleared:
		cleared = true
		GameState.raise_skill("Moving")
		GameState.award_boss_token("old_tanglestack", 1)
		var bonus_rewards: Array[String] = []
		var tanglestack_tokens := GameState.get_boss_token_count("old_tanglestack")
		if tanglestack_tokens == 1 or tanglestack_tokens % 3 == 0:
			GameState.add_item("quarantine_crate", 1)
			GameState.add_history_entry("reward", "Earned Quarantine Crate", "Old Tanglestack dropped a Quarantine Crate.")
			bonus_rewards.append("Quarantine Crate x1")
		output_label.text = str(boss_data.get("success_text", "Old Tanglestack groans as the folder slides into Quarantine."))
		if not helper_result_text.is_empty():
			output_label.text += "\n" + helper_result_text
		if not bonus_rewards.is_empty():
			output_label.text += "\nBonus rewards: %s" % ", ".join(bonus_rewards)
		reward_label.text = "Tanglestack Tokens: %d | Guaranteed reward: 1 token" % GameState.get_boss_token_count("old_tanglestack")
		emit_signal("boss_cleared", "old_tanglestack")
	elif result.get("ok", false):
		output_label.text = "Old Tanglestack grumbles but still blocks the trail. %s" % helper_result_text
	else:
		output_label.text = "Old Tanglestack snorts folder dust. %s" % helper_result_text

	_build_quick_actions()
	_build_item_actions()

func _on_quarantine_crate_pressed() -> void:
	if cleared:
		return
	if not GameState.remove_item("quarantine_crate", 1):
		output_label.text = "The inventory is out of Quarantine Crates."
		_build_item_actions()
		return

	subdued = true
	output_label.text = "The Quarantine Crate snaps around Old Tanglestack for a moment. The trail is calm enough to line up an mv."
	_build_quick_actions()
	_build_item_actions()

func _is_success(result: Dictionary) -> bool:
	if not result.get("ok", false):
		return false
	if str(result.get("command", "")) != str(boss_data.get("required_command", "mv")):
		return false
	var moved: Dictionary = result.get("moved", {})
	var expected_path := "%s/%s" % [
		LinuxSim.format_path(str(boss_data.get("destination_path", "/home/<user>/Quarantine"))),
		LinuxSim.format_path(str(boss_data.get("source_path", "/home/<user>/TanglestackLair/OldTanglestack")).get_file())
	]
	return str(moved.get("final_path", "")) == expected_path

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

func _move_shortcut_label() -> String:
	if GameState.command_has_helper_feature("mv", "move_preview"):
		return "Send to Quarantine -> %s" % _recommended_move_command()
	return "Send to Quarantine"

func _result_message_from_result(result: Dictionary) -> String:
	var command_id := str(result.get("command", ""))
	var message := str(result.get("output", ""))

	if bool(result.get("ok", false)) and command_id == "ls":
		message = LinuxSim.describe_directory(str(result.get("target_path", terminal_cwd)), sandbox_tree, {
			"pretty_output": GameState.command_has_helper_feature("ls", "pretty_output"),
			"full_paths": GameState.command_has_helper_feature("ls", "objective_preview"),
			"objective_path": LinuxSim.format_path(str(boss_data.get("destination_path", "/home/<user>/Quarantine")))
		})

	if bool(result.get("ok", false)) and command_id == "pwd" and GameState.command_has_helper_feature("pwd", "path_glow"):
		message += "\nPath glow: the Quarantine trail begins at %s." % str(result.get("cwd", terminal_cwd))

	if bool(result.get("ok", false)) and command_id == "mv" and GameState.command_has_helper_feature("mv", "move_preview"):
		var moved: Dictionary = result.get("moved", {})
		message += "\nMove preview: %s" % str(moved.get("final_path", "Quarantine"))

	return message.strip_edges()
