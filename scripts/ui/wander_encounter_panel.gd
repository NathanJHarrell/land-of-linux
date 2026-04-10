extends Control
## WanderEncounterPanel — modal panel for a single random Wander & Discover
## encounter.  Uses the EncounterEngine for sandbox filesystem, objective
## validation, and hint management.

signal closed
signal encounter_resolved(encounter_id: String)

const EncounterEngineScript := preload("res://scripts/systems/encounter_engine.gd")
const TapCommandBuilderScene := preload("res://scenes/ui/tap_command_builder.tscn")
const UI_TEXT := preload("res://scripts/ui/ui_text.gd")

# ── Internal state ───────────────────────────────────────────────────────────

var _engine: RefCounted = null       # EncounterEngine instance
var _encounter_data: Dictionary = {}
var _encounter_context: Dictionary = {}   # returned by engine.start()
var _encounter_id: String = ""
var _resolved := false
var _closing := false
var _hint_index: int = 0
var _auto_hint_timer: Timer = null
var _tap_builder = null

# ── Node references ──────────────────────────────────────────────────────────

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $Dimmer/Panel
@onready var creature_label: Label = $Dimmer/Panel/VBox/HeaderBox/CreatureLabel
@onready var skill_badge: Label = $Dimmer/Panel/VBox/HeaderBox/SkillBadge
@onready var description_label: RichTextLabel = $Dimmer/Panel/VBox/DescriptionLabel
@onready var directory_display: RichTextLabel = $Dimmer/Panel/VBox/DirectoryDisplay
@onready var input_area: VBoxContainer = $Dimmer/Panel/VBox/InputArea
@onready var hint_area: VBoxContainer = $Dimmer/Panel/VBox/HintArea
@onready var hint_button: Button = $Dimmer/Panel/VBox/HintArea/HintButton
@onready var hint_label: Label = $Dimmer/Panel/VBox/HintArea/HintLabel
@onready var result_area: VBoxContainer = $Dimmer/Panel/VBox/ResultArea
@onready var success_label: Label = $Dimmer/Panel/VBox/ResultArea/SuccessLabel
@onready var xp_label: Label = $Dimmer/Panel/VBox/ResultArea/XPLabel
@onready var loot_label: Label = $Dimmer/Panel/VBox/ResultArea/LootLabel
@onready var close_button: Button = $Dimmer/Panel/VBox/ResultArea/CloseButton

# ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	hint_button.pressed.connect(_on_hint_button_pressed)
	close_button.pressed.connect(_on_close_button_pressed)
	result_area.visible = false
	hint_label.text = ""
	ModalAnimator.animate_open(dimmer, panel)


func configure(options: Dictionary) -> void:
	_encounter_data = options.get("encounter_data", {}).duplicate(true)
	if _encounter_data.is_empty():
		_encounter_data = options.get("event", {}).duplicate(true)
	_encounter_id = str(_encounter_data.get("id", ""))

	# Create and configure the encounter engine.
	_engine = EncounterEngineScript.new()
	_engine.set_growth_stage(GameState.get_growth_stage())
	_engine.load_encounter(_encounter_data)
	_encounter_context = _engine.start()

	# Connect engine signals.
	_engine.objective_complete.connect(_on_objective_complete)

	if is_node_ready():
		_setup_ui()


func _setup_ui() -> void:
	# Header
	var creature_name: String = str(_encounter_context.get("creature_name", "Creature"))
	creature_label.text = "%s needs help!" % creature_name

	var required_skill: String = str(_encounter_data.get("required_skill", ""))
	var required_command: String = str(_encounter_data.get("required_command", ""))
	if not required_skill.is_empty():
		skill_badge.text = required_skill.capitalize()
		skill_badge.add_theme_color_override("font_color", ThemeManager.get_skill_color(required_skill))
	elif not required_command.is_empty():
		var skill_id := ThemeManager.get_command_skill(required_command)
		skill_badge.text = skill_id.capitalize() if not skill_id.is_empty() else required_command
		skill_badge.add_theme_color_override("font_color", ThemeManager.get_command_color(required_command))
	else:
		skill_badge.text = ""

	# Description — process [cmd] tags
	var desc: String = str(_encounter_context.get("description", ""))
	description_label.text = _process_cmd_tags(desc)

	# Directory display
	_refresh_directory_display()

	# Input area — age mode determines input type
	_build_input_area()

	# Hint area
	hint_label.text = ""
	hint_button.visible = true
	result_area.visible = false

	# Auto-hint timer
	var auto_delay: float = _engine.get_auto_hint_delay()
	if auto_delay > 0.0:
		_auto_hint_timer = Timer.new()
		_auto_hint_timer.wait_time = auto_delay
		_auto_hint_timer.one_shot = true
		_auto_hint_timer.timeout.connect(_on_auto_hint_timeout)
		add_child(_auto_hint_timer)
		_auto_hint_timer.start()


# ── Input Area ───────────────────────────────────────────────────────────────

func _build_input_area() -> void:
	# Clear existing children.
	for child in input_area.get_children():
		child.queue_free()
	_tap_builder = null

	var age_mode := GameState.get_age_mode()

	if age_mode == "young_explorer":
		# Tap-to-build command builder
		_tap_builder = TapCommandBuilderScene.instantiate()
		input_area.add_child(_tap_builder)
		var available_cmds := GameState.get_owned_command_tools()
		var filesystem: Dictionary = _encounter_context.get("filesystem", {})
		var cwd: String = str(_encounter_context.get("cwd", "/home/pup"))
		_tap_builder.setup(available_cmds, cwd, filesystem)
		_tap_builder.command_submitted.connect(_on_command_submitted)
	else:
		# Terminal trainee — LineEdit + RunButton
		var input_row := HBoxContainer.new()
		input_row.add_theme_constant_override("separation", 8)
		input_area.add_child(input_row)

		var line_edit := LineEdit.new()
		line_edit.name = "CommandLineEdit"
		line_edit.placeholder_text = "Type a command..."
		line_edit.custom_minimum_size = Vector2(0, 44)
		line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line_edit.text_submitted.connect(_on_command_submitted)
		input_row.add_child(line_edit)

		var run_button := Button.new()
		run_button.name = "RunButton"
		run_button.text = "Run"
		run_button.custom_minimum_size = Vector2(80, 44)
		run_button.pressed.connect(func():
			_on_command_submitted(line_edit.text)
			line_edit.clear()
		)
		input_row.add_child(run_button)


# ── Command Submission ───────────────────────────────────────────────────────

func _on_command_submitted(command_text: String) -> void:
	if _resolved:
		return
	var text := command_text.strip_edges()
	if text.is_empty():
		return

	var result: Dictionary = _engine.submit_command(text)

	# Update directory display after each command.
	_refresh_directory_display()

	# Update tap builder context if present.
	if _tap_builder != null and _tap_builder.has_method("update_context"):
		# The engine updates the filesystem internally; re-read from engine context.
		_tap_builder.update_context(str(result.get("cwd", "")), _engine._sandbox_tree)

	if not bool(result.get("ok", false)):
		var output: String = str(result.get("output", ""))
		if not output.is_empty():
			_append_to_description("\n[color=#aa4444]%s[/color]" % output)
	elif not bool(result.get("objective_met", false)):
		var output: String = str(result.get("output", ""))
		if not output.is_empty():
			_append_to_description("\n%s" % output)


# ── Objective Complete ───────────────────────────────────────────────────────

func _on_objective_complete(_enc_id: String) -> void:
	_resolved = true

	# Stop auto-hint timer.
	if _auto_hint_timer != null:
		_auto_hint_timer.stop()

	var results: Dictionary = _engine.get_results()
	var creature_name: String = str(_encounter_context.get("creature_name", "Creature"))

	# Award XP.
	var xp_rewards: Dictionary = results.get("xp_rewards", {})
	var xp_parts: Array[String] = []
	for skill_id in xp_rewards.keys():
		var amount: int = int(xp_rewards[skill_id])
		if amount > 0:
			GameState.award_xp(str(skill_id), amount)
			xp_parts.append("+%d %s XP" % [amount, str(skill_id).capitalize()])

	# Roll loot.
	var loot_table_id: String = str(results.get("loot_table_id", ""))
	var loot_items: Array[Dictionary] = []
	if not loot_table_id.is_empty() and LootSystem.has_table(loot_table_id):
		loot_items = LootSystem.roll_loot(loot_table_id, GameState.get_growth_stage())
		if not loot_items.is_empty():
			FeedbackManager.show_loot_drop(loot_items)

	# Mission board progress.
	var required_command: String = str(_encounter_data.get("required_command", ""))
	if not required_command.is_empty():
		MissionTracker.check_encounter_progress(required_command)

	# Show result area.
	input_area.visible = false
	hint_area.visible = false
	result_area.visible = true

	success_label.text = "You helped %s!" % creature_name
	xp_label.text = " | ".join(xp_parts) if not xp_parts.is_empty() else ""

	if loot_items.is_empty():
		loot_label.text = ""
		loot_label.visible = false
	else:
		var loot_texts: Array[String] = []
		for item in loot_items:
			var item_name: String = str(item.get("item_id", "Item"))
			var qty: int = int(item.get("qty", 1))
			if qty > 1:
				loot_texts.append("%s x%d" % [item_name, qty])
			else:
				loot_texts.append(item_name)
		loot_label.text = "Loot: %s" % ", ".join(loot_texts)
		loot_label.visible = true

	encounter_resolved.emit(_encounter_id)


# ── Directory Display ────────────────────────────────────────────────────────

func _refresh_directory_display() -> void:
	if _engine == null:
		return
	var cwd: String = _engine._sandbox_cwd
	var tree: Dictionary = _engine._sandbox_tree
	var desc_text: String = LinuxSim.describe_directory(cwd, tree)
	directory_display.text = "Current path: %s\n%s" % [cwd, desc_text]


# ── Hints ────────────────────────────────────────────────────────────────────

func _on_hint_button_pressed() -> void:
	_show_next_hint()


func _on_auto_hint_timeout() -> void:
	_show_next_hint()


func _show_next_hint() -> void:
	if _engine == null:
		return
	var hint_text: String = _engine.get_hint(_hint_index)
	if hint_text.is_empty():
		hint_label.text = "No more hints available."
		hint_button.visible = false
		return
	hint_label.text = _process_cmd_tags(hint_text)
	_hint_index += 1


# ── Close ────────────────────────────────────────────────────────────────────

func _on_close_button_pressed() -> void:
	_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	if _auto_hint_timer != null:
		_auto_hint_timer.stop()
	ModalAnimator.animate_close(dimmer, panel, func():
		closed.emit()
		queue_free()
	)


func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


# ── Helpers ──────────────────────────────────────────────────────────────────

## Process [cmd]...[/cmd] BBCode tags into styled text.
func _process_cmd_tags(text: String) -> String:
	# RichTextLabel uses BBCode; convert [cmd]x[/cmd] to colored monospace pills.
	var result := text
	while result.find("[cmd]") != -1:
		var start := result.find("[cmd]")
		var end := result.find("[/cmd]", start)
		if end == -1:
			break
		var cmd_name := result.substr(start + 5, end - start - 5)
		var color := ThemeManager.get_command_color(cmd_name)
		var color_hex := color.to_html(false)
		var replacement := "[color=#%s][code]%s[/code][/color]" % [color_hex, cmd_name]
		result = result.substr(0, start) + replacement + result.substr(end + 6)
	return result


func _append_to_description(text: String) -> void:
	description_label.text += text
