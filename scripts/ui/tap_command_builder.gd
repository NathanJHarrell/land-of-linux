extends VBoxContainer

## Tap-to-build command builder for Young Explorer age mode.
##
## Shows large tappable command icons, contextual argument pickers,
## a visual command preview, and a "Run!" button. The real Linux
## command text is always visible so children learn the syntax.

signal command_submitted(command_text: String)
signal cancelled

# ── Internal state ───────────────────────────────────────────────────────────

var _available_commands: Array = []
var _cwd: String = ""
var _filesystem: Dictionary = {}

var _selected_command: String = ""
var _arguments: Array[String] = []
var _needs_more_args: bool = false
var _arg_stage: int = 0  # For multi-arg commands (cp/mv): 0 = source, 1 = dest

# ── Preset names for touch/mkdir ─────────────────────────────────────────────

const NAME_PRESETS := [
	"my_file", "notes.txt", "hello.txt", "list.txt", "data.txt",
	"new_folder", "my_stuff", "projects", "backup", "work"
]

# Commands that need no arguments — auto-run immediately
const NO_ARG_COMMANDS := ["pwd"]

# Commands that take one path argument
const ONE_PATH_COMMANDS := ["cd", "ls", "rm", "rmdir", "cat", "head", "tail"]

# Commands that take a name argument (create something new)
const NAME_COMMANDS := ["touch", "mkdir"]

# Commands that take two path arguments (source + destination)
const TWO_PATH_COMMANDS := ["cp", "mv"]

# ── Node references ──────────────────────────────────────────────────────────

var _command_row: HBoxContainer
var _command_scroll: ScrollContainer
var _argument_area: VBoxContainer
var _preview_row: HBoxContainer
var _run_button: Button

# ── Setup ────────────────────────────────────────────────────────────────────

func _ready() -> void:
	_build_ui()


func setup(available_commands: Array, cwd: String, filesystem: Dictionary) -> void:
	_available_commands = available_commands.duplicate()
	_cwd = cwd
	_filesystem = filesystem.duplicate(true)
	_selected_command = ""
	_arguments.clear()
	_needs_more_args = false
	_arg_stage = 0
	if is_node_ready():
		_populate_command_row()
		_clear_argument_area()
		_build_command_preview()
		_run_button.visible = false


## Refresh context without resetting the whole builder (e.g. after cwd change).
func update_context(cwd: String, filesystem: Dictionary) -> void:
	_cwd = cwd
	_filesystem = filesystem.duplicate(true)


# ── UI construction ──────────────────────────────────────────────────────────

func _build_ui() -> void:
	# Root VBoxContainer settings
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	# ── Command row (scrollable) ─────────────────────────────────────────
	var cmd_label := Label.new()
	cmd_label.text = "Choose a command:"
	cmd_label.add_theme_font_size_override("font_size", 18)
	add_child(cmd_label)

	_command_scroll = ScrollContainer.new()
	_command_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_command_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_command_scroll.custom_minimum_size = Vector2(0, 80)
	_command_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_command_scroll)

	_command_row = HBoxContainer.new()
	_command_row.add_theme_constant_override("separation", 8)
	_command_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_command_scroll.add_child(_command_row)

	# ── Argument area ────────────────────────────────────────────────────
	var arg_label := Label.new()
	arg_label.text = "Pick an option:"
	arg_label.add_theme_font_size_override("font_size", 18)
	add_child(arg_label)

	_argument_area = VBoxContainer.new()
	_argument_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_argument_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_argument_area.add_theme_constant_override("separation", 6)
	add_child(_argument_area)

	# ── Command preview ──────────────────────────────────────────────────
	var preview_label := Label.new()
	preview_label.text = "Command:"
	preview_label.add_theme_font_size_override("font_size", 16)
	add_child(preview_label)

	_preview_row = HBoxContainer.new()
	_preview_row.add_theme_constant_override("separation", 6)
	_preview_row.custom_minimum_size = Vector2(0, 40)
	_preview_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_preview_row)

	# ── Run button ───────────────────────────────────────────────────────
	_run_button = Button.new()
	_run_button.text = "Run!"
	_run_button.custom_minimum_size = Vector2(0, 64)
	_run_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run_button.add_theme_font_size_override("font_size", 22)
	_run_button.add_theme_color_override("font_color", Color.WHITE)
	var run_style := StyleBoxFlat.new()
	run_style.bg_color = Color(0.2, 0.7, 0.3)
	run_style.corner_radius_top_left = 12
	run_style.corner_radius_top_right = 12
	run_style.corner_radius_bottom_left = 12
	run_style.corner_radius_bottom_right = 12
	run_style.content_margin_left = 16
	run_style.content_margin_right = 16
	run_style.content_margin_top = 8
	run_style.content_margin_bottom = 8
	_run_button.add_theme_stylebox_override("normal", run_style)
	var run_hover := run_style.duplicate()
	run_hover.bg_color = Color(0.25, 0.78, 0.38)
	_run_button.add_theme_stylebox_override("hover", run_hover)
	var run_pressed := run_style.duplicate()
	run_pressed.bg_color = Color(0.15, 0.6, 0.25)
	_run_button.add_theme_stylebox_override("pressed", run_pressed)
	_run_button.pressed.connect(_on_run_pressed)
	_run_button.visible = false
	add_child(_run_button)


# ── Populate command row ─────────────────────────────────────────────────────

func _populate_command_row() -> void:
	for child in _command_row.get_children():
		child.queue_free()

	for cmd_id in _available_commands:
		var button := _make_large_command_button(str(cmd_id))
		_command_row.add_child(button)


func _make_large_command_button(cmd_id: String) -> Button:
	var button := Button.new()
	var fantasy_name: String = UIConstants.ICON_LABELS.get(cmd_id, cmd_id)
	button.text = "%s\n%s" % [fantasy_name, cmd_id]
	if UIConstants.ICON_TEXTURES.has(cmd_id):
		button.icon = UIConstants.ICON_TEXTURES.get(cmd_id)
	button.custom_minimum_size = Vector2(120, 72)
	button.tooltip_text = "%s (%s)" % [fantasy_name, cmd_id]
	button.add_theme_font_size_override("font_size", 16)
	var style := UIConstants.make_card_style(
		Color(0.92, 0.90, 0.85),
		Color(0.55, 0.45, 0.35)
	)
	button.add_theme_stylebox_override("normal", style)
	var hover_style := style.duplicate()
	hover_style.bg_color = Color(0.85, 0.82, 0.75)
	button.add_theme_stylebox_override("hover", hover_style)
	button.pressed.connect(_on_command_selected.bind(cmd_id))
	return button


# ── Command selection ────────────────────────────────────────────────────────

func _on_command_selected(command_id: String) -> void:
	_selected_command = command_id
	_arguments.clear()
	_arg_stage = 0
	_needs_more_args = false

	if command_id in NO_ARG_COMMANDS:
		# No arguments needed — auto-run
		_build_command_preview()
		_run_button.visible = false
		_clear_argument_area()
		command_submitted.emit(_build_command_text())
		_reset_state()
		return

	_needs_more_args = true
	_show_argument_picker()
	_build_command_preview()
	_run_button.visible = false


# ── Argument pickers ─────────────────────────────────────────────────────────

func _show_argument_picker() -> void:
	_clear_argument_area()

	if _selected_command in ONE_PATH_COMMANDS:
		if _selected_command == "cd":
			_show_directory_picker("Choose a destination:")
		elif _selected_command == "ls":
			_show_ls_picker()
		elif _selected_command in ["rm", "cat", "head", "tail"]:
			_show_file_picker("Choose a file:")
		elif _selected_command == "rmdir":
			_show_directory_picker("Choose a folder to remove:")
	elif _selected_command in NAME_COMMANDS:
		_show_name_picker()
	elif _selected_command in TWO_PATH_COMMANDS:
		if _arg_stage == 0:
			_show_entry_picker("Choose source:")
		else:
			_show_directory_picker("Choose destination:")


func _show_directory_picker(title_text: String) -> void:
	var title := Label.new()
	title.text = title_text
	_argument_area.add_child(title)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_argument_area.add_child(flow)

	# Parent directory button
	var parent_btn := _make_arg_button(".. (up)", "..")
	flow.add_child(parent_btn)

	# Subdirectories in current directory
	var entries := LinuxSim.describe_directory_entries(_cwd, _filesystem)
	for entry in entries:
		if str(entry.get("type", "")) == "dir":
			var dir_name: String = str(entry.get("name", ""))
			var btn := _make_arg_button(dir_name, dir_name)
			flow.add_child(btn)


func _show_ls_picker() -> void:
	var title := Label.new()
	title.text = "Look where?"
	_argument_area.add_child(title)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_argument_area.add_child(flow)

	# "Here" button (no argument)
	var here_btn := _make_arg_button("Here (current folder)", "")
	flow.add_child(here_btn)

	# Subdirectories
	var entries := LinuxSim.describe_directory_entries(_cwd, _filesystem)
	for entry in entries:
		if str(entry.get("type", "")) == "dir":
			var dir_name: String = str(entry.get("name", ""))
			var btn := _make_arg_button(dir_name, dir_name)
			flow.add_child(btn)


func _show_file_picker(title_text: String) -> void:
	var title := Label.new()
	title.text = title_text
	_argument_area.add_child(title)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_argument_area.add_child(flow)

	var entries := LinuxSim.describe_directory_entries(_cwd, _filesystem)
	var has_files := false
	for entry in entries:
		if str(entry.get("type", "")) == "file":
			has_files = true
			var file_name: String = str(entry.get("name", ""))
			var btn := _make_arg_button(file_name, file_name)
			flow.add_child(btn)

	if not has_files:
		var hint := Label.new()
		hint.text = "No files here."
		hint.modulate = Color(0.6, 0.6, 0.6)
		flow.add_child(hint)


func _show_entry_picker(title_text: String) -> void:
	var title := Label.new()
	title.text = title_text
	_argument_area.add_child(title)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_argument_area.add_child(flow)

	var entries := LinuxSim.describe_directory_entries(_cwd, _filesystem)
	for entry in entries:
		var entry_name: String = str(entry.get("name", ""))
		var entry_type: String = str(entry.get("type", "file"))
		var label_text := entry_name
		if entry_type == "dir":
			label_text += "/"
		var btn := _make_arg_button(label_text, entry_name)
		flow.add_child(btn)


func _show_name_picker() -> void:
	var title := Label.new()
	if _selected_command == "mkdir":
		title.text = "Name the new folder:"
	else:
		title.text = "Name the new file:"
	_argument_area.add_child(title)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_argument_area.add_child(flow)

	# Preset name buttons
	var presets: Array
	if _selected_command == "mkdir":
		presets = ["new_folder", "my_stuff", "projects", "backup", "work"]
	else:
		presets = ["my_file.txt", "notes.txt", "hello.txt", "list.txt", "data.txt"]

	for preset_name in presets:
		var btn := _make_arg_button(str(preset_name), str(preset_name))
		flow.add_child(btn)

	# Custom text input
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	_argument_area.add_child(input_row)

	var custom_input := LineEdit.new()
	custom_input.placeholder_text = "Or type a name..."
	custom_input.custom_minimum_size = Vector2(200, 48)
	custom_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_row.add_child(custom_input)

	var use_btn := Button.new()
	use_btn.text = "Use"
	use_btn.custom_minimum_size = Vector2(80, 48)
	use_btn.pressed.connect(func():
		var custom_name := custom_input.text.strip_edges()
		if not custom_name.is_empty():
			_on_argument_selected(custom_name)
	)
	input_row.add_child(use_btn)


func _make_arg_button(label_text: String, arg_value: String) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(100, 64)
	button.add_theme_font_size_override("font_size", 16)
	var style := UIConstants.make_card_style(
		Color(0.88, 0.93, 0.96),
		Color(0.45, 0.60, 0.72)
	)
	button.add_theme_stylebox_override("normal", style)
	var hover_style := style.duplicate()
	hover_style.bg_color = Color(0.78, 0.88, 0.93)
	button.add_theme_stylebox_override("hover", hover_style)
	button.pressed.connect(_on_argument_selected.bind(arg_value))
	return button


# ── Argument handling ────────────────────────────────────────────────────────

func _on_argument_selected(arg: String) -> void:
	_arguments.append(arg)

	if _selected_command in TWO_PATH_COMMANDS:
		if _arg_stage == 0:
			# Got source, now need destination
			_arg_stage = 1
			_build_command_preview()
			_show_argument_picker()
			return
		else:
			# Got both source and destination
			_needs_more_args = false
	else:
		_needs_more_args = false

	_build_command_preview()
	_clear_argument_area()

	# Show a confirmation hint
	var hint := Label.new()
	hint.text = "Command ready! Tap Run! to execute."
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate = Color(0.3, 0.7, 0.3)
	_argument_area.add_child(hint)

	_run_button.visible = true


# ── Command preview ──────────────────────────────────────────────────────────

func _build_command_preview() -> void:
	for child in _preview_row.get_children():
		child.queue_free()

	if _selected_command.is_empty():
		var placeholder := Label.new()
		placeholder.text = "Tap a command above to start building."
		placeholder.modulate = Color(0.5, 0.5, 0.5)
		_preview_row.add_child(placeholder)
		return

	# Command pill
	var cmd_pill := _make_preview_pill(_selected_command, Color(0.3, 0.5, 0.7))
	_preview_row.add_child(cmd_pill)

	# Argument pills
	for arg in _arguments:
		if not arg.is_empty():
			var arg_pill := _make_preview_pill(arg, Color(0.5, 0.65, 0.4))
			_preview_row.add_child(arg_pill)

	# Pending indicator
	if _needs_more_args:
		var pending := Label.new()
		if _selected_command in TWO_PATH_COMMANDS and _arg_stage == 1:
			pending.text = "[pick destination...]"
		else:
			pending.text = "[pick option...]"
		pending.modulate = Color(0.6, 0.6, 0.6)
		_preview_row.add_child(pending)

	# Full command text in monospace
	var full_text := Label.new()
	full_text.text = "  =  %s" % _build_command_text()
	full_text.add_theme_font_size_override("font_size", 14)
	full_text.modulate = Color(0.4, 0.4, 0.4)
	_preview_row.add_child(full_text)


func _make_preview_pill(text: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(label)

	return panel


# ── Build final command text ─────────────────────────────────────────────────

func _build_command_text() -> String:
	if _selected_command.is_empty():
		return ""

	var parts: Array[String] = [_selected_command]
	for arg in _arguments:
		if not arg.is_empty():
			parts.append(arg)
	return " ".join(parts)


# ── Run ──────────────────────────────────────────────────────────────────────

func _on_run_pressed() -> void:
	var cmd_text := _build_command_text()
	if cmd_text.is_empty():
		return
	command_submitted.emit(cmd_text)
	_reset_state()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cancelled.emit()
		_reset_state()
		get_viewport().set_input_as_handled()


func _reset_state() -> void:
	_selected_command = ""
	_arguments.clear()
	_arg_stage = 0
	_needs_more_args = false
	_run_button.visible = false
	_clear_argument_area()
	_build_command_preview()


# ── Helpers ──────────────────────────────────────────────────────────────────

func _clear_argument_area() -> void:
	if _argument_area == null:
		return
	for child in _argument_area.get_children():
		child.queue_free()
