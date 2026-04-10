extends Control
## ExpeditionPanel -- modal UI that runs an expedition from start to finish.
##
## For each encounter: shows creature info, renders directory tree, provides
## command input (tap-to-build or typing based on age mode), handles hints,
## shows results, and drives advancement through the ExpeditionRunner.

signal closed
signal expedition_completed(expedition_id: String)

const ExpeditionRunnerScript := preload("res://scripts/systems/expedition_runner.gd")
const TapCommandBuilderScene := preload("res://scenes/ui/tap_command_builder.tscn")

var _runner = null  # ExpeditionRunner
var _expedition_id: String = ""
var _growth_stage: String = "tiny_pup"
var _closing := false
var _current_context: Dictionary = {}  # from EncounterEngine.start()
var _hint_index: int = 0
var _encounter_active: bool = false
var _tap_builder = null  # TapCommandBuilder instance (if age mode is young_explorer)

# -- Node references (populated in _ready) ---------------------------------

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $Dimmer/Panel
@onready var title_label: Label = $Dimmer/Panel/VBox/HeaderBox/TitleLabel
@onready var progress_label: Label = $Dimmer/Panel/VBox/HeaderBox/ProgressLabel

@onready var encounter_area: VBoxContainer = $Dimmer/Panel/VBox/Scroll/EncounterArea
@onready var creature_label: Label = $Dimmer/Panel/VBox/Scroll/EncounterArea/CreatureLabel
@onready var directory_display: RichTextLabel = $Dimmer/Panel/VBox/Scroll/EncounterArea/DirectoryDisplay
@onready var command_input_area: VBoxContainer = $Dimmer/Panel/VBox/Scroll/EncounterArea/CommandInput
@onready var hint_button: Button = $Dimmer/Panel/VBox/Scroll/EncounterArea/HintButton
@onready var hint_label: Label = $Dimmer/Panel/VBox/Scroll/EncounterArea/HintLabel
@onready var output_label: Label = $Dimmer/Panel/VBox/Scroll/EncounterArea/OutputLabel

@onready var result_area: VBoxContainer = $Dimmer/Panel/VBox/Scroll/ResultArea
@onready var result_label: Label = $Dimmer/Panel/VBox/Scroll/ResultArea/ResultLabel
@onready var next_button: Button = $Dimmer/Panel/VBox/Scroll/ResultArea/NextButton

@onready var completion_area: VBoxContainer = $Dimmer/Panel/VBox/Scroll/CompletionArea
@onready var completion_label: Label = $Dimmer/Panel/VBox/Scroll/CompletionArea/CompletionLabel
@onready var rewards_label: Label = $Dimmer/Panel/VBox/Scroll/CompletionArea/RewardsLabel
@onready var close_button: Button = $Dimmer/Panel/VBox/Scroll/CompletionArea/CloseButton


# =========================================================================
#  Configuration
# =========================================================================

## Called before adding to the tree. Receives:
##   expedition_data  -- single expedition definition dict
##   encounters_data  -- full encounters.json parsed dict (or id->def map)
##   growth_stage     -- player's current growth stage string
func configure(options: Dictionary) -> void:
	var expedition_data: Dictionary = options.get("expedition_data", {})
	var encounters_data: Dictionary = options.get("encounters_data", {})
	_growth_stage = str(options.get("growth_stage", GameState.get_growth_stage()))
	_expedition_id = str(expedition_data.get("id", ""))

	_runner = ExpeditionRunnerScript.new()
	_runner.load_expedition(expedition_data, encounters_data)

	if is_node_ready():
		_begin_expedition()


# =========================================================================
#  Lifecycle
# =========================================================================

func _ready() -> void:
	hint_button.pressed.connect(_on_hint_pressed)
	next_button.pressed.connect(_on_next_pressed)
	close_button.pressed.connect(_on_close_pressed)

	result_area.visible = false
	completion_area.visible = false
	hint_label.text = ""
	output_label.text = ""

	if _runner != null:
		_begin_expedition()

	ModalAnimator.animate_open(dimmer, panel)


func _begin_expedition() -> void:
	var context: Dictionary = _runner.start(_growth_stage)
	title_label.text = str(context.get("expedition_name", "Expedition"))
	_show_current_encounter()


# =========================================================================
#  Encounter display
# =========================================================================

func _show_current_encounter() -> void:
	var engine = _runner.get_current_engine()
	if engine == null:
		_show_completion()
		return

	_encounter_active = true
	_hint_index = 0
	hint_label.text = ""
	output_label.text = ""

	# Start the encounter engine (generates sandbox tree, etc.)
	_current_context = engine.start()

	# Update header progress.
	var progress: Dictionary = _runner.get_progress()
	progress_label.text = "Encounter %d / %d" % [progress["current"], progress["total"]]

	# Show encounter area, hide result/completion.
	encounter_area.visible = true
	result_area.visible = false
	completion_area.visible = false

	# Creature info.
	var enc_data: Dictionary = _runner.get_current_encounter()
	var creature_name: String = str(enc_data.get("creature_name", "???"))
	var description: String = str(enc_data.get("description", ""))
	creature_label.text = "%s\n%s" % [creature_name, _process_tags(description)]

	# Directory tree display.
	var cwd: String = str(_current_context.get("cwd", "/home/pup"))
	var filesystem: Dictionary = _current_context.get("filesystem", {})
	var dir_text: String = LinuxSim.describe_directory(cwd, filesystem, { "pretty_output": true })
	directory_display.bbcode_enabled = true
	directory_display.text = "[code]%s$ ls\n%s[/code]" % [cwd, dir_text]

	# Command input -- tap-to-build or typing based on age mode.
	_build_command_input(enc_data, cwd, filesystem)

	# Hint button visibility.
	var hints: Array = enc_data.get("hints", [])
	hint_button.visible = not hints.is_empty()

	# Auto-hint for young players.
	var auto_delay: float = engine.get_auto_hint_delay()
	if auto_delay > 0.0 and not hints.is_empty():
		var timer := get_tree().create_timer(auto_delay)
		timer.timeout.connect(func():
			if _encounter_active and _hint_index == 0:
				_on_hint_pressed()
		)


func _build_command_input(enc_data: Dictionary, cwd: String, filesystem: Dictionary) -> void:
	# Clear previous input widgets.
	for child in command_input_area.get_children():
		child.queue_free()
	_tap_builder = null

	# Determine allowed commands for this encounter.
	var required_cmd: String = str(enc_data.get("required_command", ""))
	var allowed: Array = Array(enc_data.get("allowed_commands", []))
	if allowed.is_empty() and not required_cmd.is_empty():
		allowed = ["pwd", "ls", required_cmd]

	var age_mode: String = GameState.get_age_mode()
	if age_mode == "young_explorer":
		_tap_builder = TapCommandBuilderScene.instantiate()
		command_input_area.add_child(_tap_builder)
		_tap_builder.setup(allowed, cwd, filesystem)
		_tap_builder.command_submitted.connect(_on_command_submitted)
	else:
		# Terminal Trainee -- LineEdit + Run button.
		var input_row := HBoxContainer.new()
		input_row.add_theme_constant_override("separation", 8)
		command_input_area.add_child(input_row)

		var line_edit := LineEdit.new()
		line_edit.placeholder_text = "Type your command..."
		line_edit.custom_minimum_size = Vector2(0, 48)
		line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line_edit.text_submitted.connect(_on_command_submitted)
		input_row.add_child(line_edit)

		var run_btn := Button.new()
		run_btn.text = "Run"
		run_btn.custom_minimum_size = Vector2(80, 48)
		run_btn.pressed.connect(func():
			var text := line_edit.text.strip_edges()
			if not text.is_empty():
				_on_command_submitted(text)
				line_edit.clear()
		)
		input_row.add_child(run_btn)


# =========================================================================
#  Command handling
# =========================================================================

func _on_command_submitted(command_text: String) -> void:
	if not _encounter_active:
		return

	var engine = _runner.get_current_engine()
	if engine == null:
		return

	var result: Dictionary = engine.submit_command(command_text)
	var ok: bool = result.get("ok", false)
	var obj_met: bool = result.get("objective_met", false)
	var output_text: String = str(result.get("output", ""))

	# Update cwd display in directory panel.
	var new_cwd: String = str(result.get("cwd", _current_context.get("cwd", "")))
	_current_context["cwd"] = new_cwd
	_current_context["filesystem"] = engine._sandbox_tree

	# If ls was run, show pretty directory output.
	var cmd_name: String = str(result.get("command", ""))
	if ok and cmd_name == "ls":
		var target_path: String = new_cwd
		# If ls had a path argument, resolve it.
		var args: Array = result.get("args", [])
		if not args.is_empty():
			var arg_path: String = str(args[0])
			if arg_path.begins_with("/"):
				target_path = arg_path
			elif new_cwd == "/":
				target_path = "/%s" % arg_path
			else:
				target_path = "%s/%s" % [new_cwd, arg_path]
		output_text = LinuxSim.describe_directory(target_path, engine._sandbox_tree, { "pretty_output": true })

	# Update directory display.
	var dir_text: String = LinuxSim.describe_directory(new_cwd, engine._sandbox_tree, { "pretty_output": true })
	directory_display.text = "[code]%s$ %s\n%s\n\n%s$ ls\n%s[/code]" % [
		new_cwd, command_text, output_text, new_cwd, dir_text
	]

	# Update tap builder context if present.
	if _tap_builder != null:
		_tap_builder.update_context(new_cwd, engine._sandbox_tree)

	if not ok:
		output_label.text = output_text
		return

	output_label.text = output_text

	if obj_met:
		_encounter_active = false
		_show_encounter_result()


func _show_encounter_result() -> void:
	var engine = _runner.get_current_engine()
	if engine == null:
		return

	var results: Dictionary = engine.get_results()
	var xp_rewards: Dictionary = results.get("xp_rewards", {})

	# Build result text.
	var lines: Array[String] = ["Success!"]
	for skill_id in xp_rewards.keys():
		var amount := int(xp_rewards[skill_id])
		lines.append("+%d %s XP" % [amount, str(skill_id).capitalize()])

	result_label.text = "\n".join(lines)
	result_area.visible = true

	# Show XP drops via FeedbackManager.
	for skill_id in xp_rewards.keys():
		var amount := int(xp_rewards[skill_id])
		FeedbackManager.show_xp_drop(str(skill_id), amount)

	# Update next button text.
	var progress: Dictionary = _runner.get_progress()
	if progress["current"] >= progress["total"]:
		next_button.text = "Complete Expedition"
	else:
		next_button.text = "Next Encounter"


# =========================================================================
#  Navigation
# =========================================================================

func _on_next_pressed() -> void:
	var has_more: bool = _runner.advance()
	if has_more:
		_show_current_encounter()
	else:
		_show_completion()


func _show_completion() -> void:
	encounter_area.visible = false
	result_area.visible = false
	completion_area.visible = true

	var results: Dictionary = _runner.get_results()
	var success: bool = results.get("success", false)
	var total_xp: Dictionary = results.get("total_xp", {})
	var xp_mult: float = results.get("xp_multiplier", 1.0)
	var loot_table_id: String = results.get("loot_table_id", "")

	# Header.
	if success:
		completion_label.text = "Expedition Complete!"
	else:
		completion_label.text = "Expedition Finished"

	# Award XP via GameState.
	for skill_id in total_xp.keys():
		var amount := int(total_xp[skill_id])
		if amount > 0:
			GameState.award_xp(str(skill_id), amount)

	# Build rewards summary.
	var reward_lines: Array[String] = []
	reward_lines.append("Encounters: %d / %d" % [
		results.get("encounters_completed", 0),
		results.get("encounters_total", 0),
	])
	if xp_mult > 1.0:
		reward_lines.append("XP Multiplier: x%.1f" % xp_mult)

	for skill_id in total_xp.keys():
		var amount := int(total_xp[skill_id])
		if amount > 0:
			reward_lines.append("+%d %s XP" % [amount, str(skill_id).capitalize()])

	# Roll bonus loot.
	if not loot_table_id.is_empty() and LootSystem.has_table(loot_table_id):
		var loot: Array = LootSystem.roll_loot(loot_table_id, _growth_stage)
		if not loot.is_empty():
			reward_lines.append("")
			reward_lines.append("Bonus Loot:")
			for item in loot:
				var item_id: String = str(item.get("item_id", ""))
				var qty: int = int(item.get("qty", 1))
				var rarity: String = str(item.get("rarity", "common"))
				if qty > 1:
					reward_lines.append("  %dx %s (%s)" % [qty, item_id, rarity])
				else:
					reward_lines.append("  %s (%s)" % [item_id, rarity])
			FeedbackManager.show_loot_drop(loot)

	rewards_label.text = "\n".join(reward_lines)

	# Record in GameState stats.
	GameState.record_expedition_completed()

	# Emit completion signal.
	expedition_completed.emit(_expedition_id)


# =========================================================================
#  Hints
# =========================================================================

func _on_hint_pressed() -> void:
	var engine = _runner.get_current_engine()
	if engine == null:
		return

	var hint_text: String = engine.get_hint(_hint_index)
	if hint_text.is_empty():
		hint_label.text = "No more hints available."
	else:
		hint_label.text = _process_tags(hint_text)
		_hint_index += 1


# =========================================================================
#  Close
# =========================================================================

func _on_close_pressed() -> void:
	_close_panel()


func _close_panel() -> void:
	if _closing:
		return
	_closing = true
	ModalAnimator.animate_close(dimmer, panel, func():
		closed.emit()
		queue_free()
	)


func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_panel()


# =========================================================================
#  Helpers
# =========================================================================

func _process_tags(text: String) -> String:
	if text.find("[cmd]") != -1:
		return CommandLabel.process_command_tags(text)
	return text
