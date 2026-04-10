extends Control

## Leaderboard panel — modal overlay showing ranked player lists.
## Uses OnlineService for data (mock or live).

signal closed

# ── Tab definitions ──────────────────────────────────────────────────────────

const TAB_DEFS: Array[Dictionary] = [
	{ "id": "total",         "label": "Total Level" },
	{ "id": "pathfinding",   "label": "Pathfinding" },
	{ "id": "scouting",      "label": "Scouting" },
	{ "id": "construction",  "label": "Construction" },
	{ "id": "crafting",      "label": "Crafting" },
	{ "id": "reading",       "label": "Reading" },
	{ "id": "investigation", "label": "Investigation" },
	{ "id": "permissions",   "label": "Permissions" },
	{ "id": "plumbing",      "label": "Plumbing" },
]

## Growth stage display names for badges
const STAGE_BADGES: Dictionary = {
	"tiny_pup": "Tiny Pup",
	"young_pup": "Young Pup",
	"brave_dog": "Brave Dog",
	"wise_dog": "Wise Dog",
	"elder_guide": "Elder Guide",
	"ascended_guide": "Ascended",
	"mythic_guardian": "Mythic",
}

var _closing: bool = false
var _active_tab: String = "total"
var _current_data: Array = []
var _tab_buttons: Array[Button] = []

@onready var tab_container: HBoxContainer = $Dimmer/Panel/VBox/TabScroll/TabRow
@onready var your_rank_label: Label = $Dimmer/Panel/VBox/YourRankLabel
@onready var list_container: VBoxContainer = $Dimmer/Panel/VBox/ListScroll/ListRows
@onready var privacy_label: Label = $Dimmer/Panel/VBox/PrivacyLabel
@onready var close_button: Button = $Dimmer/Panel/VBox/BottomRow/CloseButton
@onready var refresh_button: Button = $Dimmer/Panel/VBox/BottomRow/RefreshButton


# ══════════════════════════════════════════════════════════════════════════════
#  LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func configure(_options: Dictionary = {}) -> void:
	if is_node_ready():
		_refresh_data()


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	refresh_button.pressed.connect(_on_refresh_pressed)
	OnlineService.leaderboard_updated.connect(_on_leaderboard_updated)

	_build_tabs()
	_refresh_data()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)


func _exit_tree() -> void:
	if OnlineService.leaderboard_updated.is_connected(_on_leaderboard_updated):
		OnlineService.leaderboard_updated.disconnect(_on_leaderboard_updated)


# ══════════════════════════════════════════════════════════════════════════════
#  TABS
# ══════════════════════════════════════════════════════════════════════════════

func _build_tabs() -> void:
	for child in tab_container.get_children():
		child.queue_free()
	_tab_buttons.clear()

	for tab_def in TAB_DEFS:
		var btn: Button = Button.new()
		btn.text = str(tab_def["label"])
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(100, 36)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var tab_id: String = str(tab_def["id"])
		btn.pressed.connect(_on_tab_pressed.bind(tab_id, btn))
		tab_container.add_child(btn)
		_tab_buttons.append(btn)

		if tab_id == _active_tab:
			btn.button_pressed = true


func _on_tab_pressed(tab_id: String, btn: Button) -> void:
	_active_tab = tab_id
	# Update toggle visuals
	for b in _tab_buttons:
		b.button_pressed = (b == btn)
	_refresh_data()


# ══════════════════════════════════════════════════════════════════════════════
#  DATA
# ══════════════════════════════════════════════════════════════════════════════

func _refresh_data() -> void:
	OnlineService.fetch_leaderboard(_active_tab)


func _on_leaderboard_updated(board_data: Array) -> void:
	_current_data = board_data
	_rebuild_list()


func _on_refresh_pressed() -> void:
	_refresh_data()


# ══════════════════════════════════════════════════════════════════════════════
#  LIST DISPLAY
# ══════════════════════════════════════════════════════════════════════════════

func _rebuild_list() -> void:
	# Clear existing rows
	for child in list_container.get_children():
		child.queue_free()

	# Find the current player entry for the "Your Rank" summary
	var player_entry: Dictionary = {}
	for entry in _current_data:
		if entry.get("is_current_player", false):
			player_entry = entry
			break

	if not player_entry.is_empty():
		your_rank_label.text = "Your Rank: #%d  |  %s  |  %s  |  Level %d" % [
			int(player_entry.get("rank", 0)),
			str(player_entry.get("puppy_name", "?")),
			str(player_entry.get("active_title", "")),
			int(player_entry.get("value", 0)),
		]
	else:
		your_rank_label.text = "Your Rank: Not ranked (opt in via Settings)"

	# Build a row for each entry
	for entry in _current_data:
		var row: PanelContainer = _build_row(entry)
		list_container.add_child(row)

	# Privacy notice
	privacy_label.text = "Leaderboard is optional. Toggle in Settings."


func _build_row(entry: Dictionary) -> PanelContainer:
	var row: PanelContainer = PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, 40)

	var is_player: bool = entry.get("is_current_player", false)

	# Highlight the player row with a StyleBoxFlat
	if is_player:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.25, 0.45, 0.25, 0.4)
		style.corner_radius_top_left = 4
		style.corner_radius_top_right = 4
		style.corner_radius_bottom_left = 4
		style.corner_radius_bottom_right = 4
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		style.content_margin_top = 4.0
		style.content_margin_bottom = 4.0
		row.add_theme_stylebox_override("panel", style)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 12)
	row.add_child(hbox)

	# Rank
	var rank_label: Label = Label.new()
	rank_label.text = "#%d" % int(entry.get("rank", 0))
	rank_label.custom_minimum_size = Vector2(50, 0)
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if is_player:
		rank_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	hbox.add_child(rank_label)

	# Puppy name
	var name_label: Label = Label.new()
	name_label.text = str(entry.get("puppy_name", "???"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_player:
		name_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	hbox.add_child(name_label)

	# Growth stage badge
	var stage_id: String = str(entry.get("growth_stage", "tiny_pup"))
	var badge_label: Label = Label.new()
	badge_label.text = "[%s]" % STAGE_BADGES.get(stage_id, stage_id.capitalize())
	badge_label.custom_minimum_size = Vector2(100, 0)
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.add_theme_color_override("font_color", _stage_color(stage_id))
	hbox.add_child(badge_label)

	# Active title
	var title_label: Label = Label.new()
	title_label.text = str(entry.get("active_title", ""))
	title_label.custom_minimum_size = Vector2(140, 0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hbox.add_child(title_label)

	# Level value
	var value_label: Label = Label.new()
	value_label.text = "Lv %d" % int(entry.get("value", 0))
	value_label.custom_minimum_size = Vector2(70, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if is_player:
		value_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	hbox.add_child(value_label)

	return row


func _stage_color(stage_id: String) -> Color:
	match stage_id:
		"mythic_guardian":
			return Color(1.0, 0.84, 0.0)
		"ascended_guide":
			return Color(0.7, 0.5, 1.0)
		"elder_guide":
			return Color(0.4, 0.8, 1.0)
		"wise_dog":
			return Color(0.3, 0.9, 0.5)
		"brave_dog":
			return Color(0.9, 0.6, 0.2)
		"young_pup":
			return Color(0.8, 0.8, 0.8)
		_:
			return Color(0.6, 0.6, 0.6)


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
