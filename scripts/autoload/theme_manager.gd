extends Node

var theme: Theme


func _ready() -> void:
	theme = Theme.new()
	_setup_label()
	_setup_panel_container()
	_setup_button()
	_setup_line_edit()
	_setup_option_button()
	_setup_tab_container()
	_setup_progress_bar()
	_setup_scrollbar()
	# Apply on next frame to ensure root Window is fully ready
	call_deferred("_apply_to_root")

func _apply_to_root() -> void:
	get_tree().root.theme = theme
	# Also apply to any existing Control children of root (catches AppRoot)
	for child in get_tree().root.get_children():
		if child is Control:
			child.theme = theme

func apply_to(control: Control) -> void:
	control.theme = theme

# -- Colors --

const COL_BG := Color(0.957, 0.941, 0.882)        # #F5F0E1 cream
const COL_PANEL := Color(1.0, 0.973, 0.933)        # #FFF8EE warm white
const COL_BORDER := Color(0.769, 0.659, 0.510)     # #C4A882 warm brown
const COL_TEXT := Color(0.243, 0.173, 0.110)        # #3E2C1C dark brown
const COL_BTN := Color(0.659, 0.773, 0.627)        # #A8C5A0 sage green
const COL_BTN_HOVER := Color(0.588, 0.714, 0.557)  # #96B68E deeper sage
const COL_BTN_PRESS := Color(0.541, 0.675, 0.510)  # #8AAC82 deep sage
const COL_BTN_BORDER := Color(0.478, 0.604, 0.447) # #7A9A72 dark sage
const COL_DISABLED := Color(0.784, 0.784, 0.753)   # #C8C8C0
const COL_DISABLED_TEXT := Color(0.604, 0.565, 0.502) # muted brown

const FONT_SIZE_BASE := 18
const FONT_SIZE_BUTTON := 18

# -- Skill Colors --

const SKILL_COLORS := {
	"pathfinding": Color(0.29, 0.56, 0.85),   # blue
	"scouting": Color(0.85, 0.68, 0.24),       # gold/amber
	"construction": Color(0.33, 0.69, 0.38),   # green
	"crafting": Color(0.90, 0.58, 0.24),        # orange
	"reading": Color(0.60, 0.36, 0.71),         # purple
	"investigation": Color(0.24, 0.71, 0.66),   # teal
	"permissions": Color(0.82, 0.28, 0.28),     # red
	"plumbing": Color(0.68, 0.71, 0.74),        # silver
}

# -- Command-to-Skill Mapping --

const COMMAND_SKILLS := {
	"pwd": "pathfinding", "cd": "pathfinding", "pushd": "pathfinding", "popd": "pathfinding",
	"ls": "scouting", "find": "scouting",
	"touch": "construction", "mkdir": "construction", "cp": "construction", "echo": "construction",
	"mv": "crafting", "rm": "crafting", "rmdir": "crafting", "ln": "crafting",
	"cat": "reading", "head": "reading", "tail": "reading", "less": "reading", "wc": "reading",
	"grep": "investigation", "sort": "investigation", "diff": "investigation", "uniq": "investigation",
	"chmod": "permissions", "chown": "permissions", "sudo": "permissions", "su": "permissions",
	"pipe": "plumbing", "redirect": "plumbing", "append": "plumbing", "tee": "plumbing",
}

# -- Command Fantasy Names --

const COMMAND_FANTASY_NAMES := {
	"pwd": "Compass", "ls": "Binoculars", "cd": "Door", "find": "Tracker",
	"touch": "Seed", "mkdir": "Blueprint", "cp": "Mirror", "echo": "Voice",
	"mv": "Crate", "rm": "Eraser", "rmdir": "Demolisher", "ln": "Thread",
	"cat": "Scroll Reader", "grep": "Magnifier", "chmod": "Key Ring",
	"pushd": "Breadcrumbs", "popd": "Breadcrumbs",
	"head": "Peek Top", "tail": "Peek Bottom", "less": "Slow Reader", "wc": "Counter",
	"sort": "Organizer", "diff": "Comparer", "uniq": "Deduplicator",
	"chown": "Deed", "sudo": "Crown", "su": "Disguise",
}

# -- Helpers --

func _flat(bg: Color, border: Color, corner: int, border_w: int, margin_h: int, margin_v: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(corner)
	s.content_margin_left = margin_h
	s.content_margin_right = margin_h
	s.content_margin_top = margin_v
	s.content_margin_bottom = margin_v
	return s

func _empty_style() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()

# -- Control setup --

func _setup_label() -> void:
	theme.set_color("font_color", "Label", COL_TEXT)
	theme.set_font_size("font_size", "Label", FONT_SIZE_BASE)

func _setup_panel_container() -> void:
	var panel := _flat(COL_PANEL, COL_BORDER, 16, 2, 16, 16)
	theme.set_stylebox("panel", "PanelContainer", panel)

func _setup_button() -> void:
	var normal := _flat(COL_BTN, COL_BTN_BORDER, 12, 2, 12, 8)
	var hover := _flat(COL_BTN_HOVER, COL_BTN_BORDER, 12, 2, 12, 8)
	var pressed := _flat(COL_BTN_PRESS, Color(0.420, 0.545, 0.392), 12, 2, 12, 8)
	var disabled := _flat(COL_DISABLED, Color(0.659, 0.659, 0.627), 12, 2, 12, 8)
	var focus := _flat(COL_BTN, Color(0.380, 0.520, 0.350), 12, 3, 12, 8)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", focus)

	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_TEXT)
	theme.set_color("font_pressed_color", "Button", COL_TEXT)
	theme.set_color("font_disabled_color", "Button", COL_DISABLED_TEXT)
	theme.set_font_size("font_size", "Button", FONT_SIZE_BUTTON)

func _setup_line_edit() -> void:
	var normal := _flat(COL_PANEL, COL_BORDER, 10, 2, 10, 6)
	var focus := _flat(COL_PANEL, COL_BTN_BORDER, 10, 3, 10, 6)
	theme.set_stylebox("normal", "LineEdit", normal)
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", COL_TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", COL_DISABLED_TEXT)
	theme.set_color("caret_color", "LineEdit", COL_TEXT)
	theme.set_font_size("font_size", "LineEdit", FONT_SIZE_BASE)

func _setup_option_button() -> void:
	var normal := _flat(COL_BTN, COL_BTN_BORDER, 12, 2, 12, 8)
	var hover := _flat(COL_BTN_HOVER, COL_BTN_BORDER, 12, 2, 12, 8)
	var pressed := _flat(COL_BTN_PRESS, Color(0.420, 0.545, 0.392), 12, 2, 12, 8)
	var focus := _flat(COL_BTN, Color(0.380, 0.520, 0.350), 12, 3, 12, 8)

	theme.set_stylebox("normal", "OptionButton", normal)
	theme.set_stylebox("hover", "OptionButton", hover)
	theme.set_stylebox("pressed", "OptionButton", pressed)
	theme.set_stylebox("focus", "OptionButton", focus)

	theme.set_color("font_color", "OptionButton", COL_TEXT)
	theme.set_color("font_hover_color", "OptionButton", COL_TEXT)
	theme.set_color("font_pressed_color", "OptionButton", COL_TEXT)
	theme.set_font_size("font_size", "OptionButton", FONT_SIZE_BUTTON)

func _setup_tab_container() -> void:
	var panel := _flat(COL_PANEL, COL_BORDER, 12, 2, 12, 12)
	var tab_selected := _flat(COL_PANEL, COL_BORDER, 8, 2, 12, 6)
	tab_selected.border_width_bottom = 0
	var tab_unselected := _flat(Color(0.925, 0.910, 0.871), COL_BORDER, 8, 1, 12, 6)
	tab_unselected.border_width_bottom = 0
	var tab_hovered := _flat(Color(0.949, 0.933, 0.898), COL_BORDER, 8, 1, 12, 6)
	tab_hovered.border_width_bottom = 0

	theme.set_stylebox("panel", "TabContainer", panel)
	theme.set_stylebox("tab_selected", "TabContainer", tab_selected)
	theme.set_stylebox("tab_unselected", "TabContainer", tab_unselected)
	theme.set_stylebox("tab_hovered", "TabContainer", tab_hovered)
	theme.set_color("font_selected_color", "TabContainer", COL_TEXT)
	theme.set_color("font_unselected_color", "TabContainer", COL_DISABLED_TEXT)
	theme.set_color("font_hovered_color", "TabContainer", COL_TEXT)
	theme.set_font_size("font_size", "TabContainer", FONT_SIZE_BASE)

func _setup_progress_bar() -> void:
	var bg := _flat(Color(0.925, 0.910, 0.871), COL_BORDER, 8, 1, 0, 0)
	var fill := _flat(COL_BTN, COL_BTN_BORDER, 8, 1, 0, 0)
	theme.set_stylebox("background", "ProgressBar", bg)
	theme.set_stylebox("fill", "ProgressBar", fill)
	theme.set_color("font_color", "ProgressBar", COL_TEXT)
	theme.set_font_size("font_size", "ProgressBar", 14)

func _setup_scrollbar() -> void:
	var scroll_bg := _flat(Color(0.925, 0.910, 0.871), Color(0, 0, 0, 0), 6, 0, 2, 2)
	var grabber := _flat(COL_BORDER, Color(0, 0, 0, 0), 6, 0, 2, 2)
	var grabber_hover := _flat(COL_BTN_HOVER, Color(0, 0, 0, 0), 6, 0, 2, 2)
	var grabber_pressed := _flat(COL_BTN_PRESS, Color(0, 0, 0, 0), 6, 0, 2, 2)

	for type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type, scroll_bg)
		theme.set_stylebox("grabber", type, grabber)
		theme.set_stylebox("grabber_highlight", type, grabber_hover)
		theme.set_stylebox("grabber_pressed", type, grabber_pressed)

# -- Skill / Command Helpers --

func get_skill_color(skill_id: String) -> Color:
	if SKILL_COLORS.has(skill_id):
		return SKILL_COLORS[skill_id]
	return COL_TEXT

func get_command_skill(command: String) -> String:
	if COMMAND_SKILLS.has(command):
		return COMMAND_SKILLS[command]
	return ""

func get_command_color(command: String) -> Color:
	var skill := get_command_skill(command)
	if skill != "":
		return get_skill_color(skill)
	return COL_TEXT

func get_command_fantasy_name(command: String) -> String:
	if COMMAND_FANTASY_NAMES.has(command):
		return COMMAND_FANTASY_NAMES[command]
	return command
