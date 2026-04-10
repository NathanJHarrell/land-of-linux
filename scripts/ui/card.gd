class_name UICard
extends PanelContainer

@onready var title_label: Label = $Margin/VBox/TitleRow/TitleLabel
@onready var badge_label: Label = $Margin/VBox/TitleRow/BadgeLabel
@onready var body_label: Label = $Margin/VBox/BodyLabel
@onready var progress_bar: ProgressBar = $Margin/VBox/ProgressBar
@onready var action_button: Button = $Margin/VBox/ActionButton
@onready var footer_label: Label = $Margin/VBox/FooterLabel
@onready var body_container: VBoxContainer = $Margin/VBox

var _pending_config: Dictionary = {}
var _connected_action: Callable = Callable()

const STYLE_COLORS := {
	"rarity_mythic": {"bg": Color(0.90, 0.78, 0.95), "border": Color(0.58, 0.24, 0.72)},
	"rarity_legendary": {"bg": Color(0.98, 0.91, 0.62), "border": Color(0.78, 0.56, 0.12)},
	"rarity_rare": {"bg": Color(0.83, 0.78, 0.95), "border": Color(0.42, 0.31, 0.72)},
	"rarity_common": {"bg": Color(0.86, 0.91, 0.94), "border": Color(0.38, 0.48, 0.56)},
	"done": {"bg": Color(0.83, 0.92, 0.84), "border": Color(0.42, 0.65, 0.45)},
	"current": {"bg": Color(0.98, 0.95, 0.82), "border": Color(0.78, 0.68, 0.32)},
	"default": {"bg": Color(1.0, 0.973, 0.933), "border": Color(0.769, 0.659, 0.510)},
}

func _ready() -> void:
	if not _pending_config.is_empty():
		_apply_config(_pending_config)


func configure(config: Dictionary) -> void:
	_pending_config = config.duplicate()
	if is_node_ready():
		_apply_config(_pending_config)


func _apply_config(config: Dictionary) -> void:
	if config.has("title"):
		title_label.text = config["title"]
	else:
		title_label.text = ""

	if config.has("badge") and config["badge"] != "":
		badge_label.text = config["badge"]
		badge_label.visible = true
	else:
		badge_label.visible = false

	if config.has("body"):
		body_label.text = config["body"]
		body_label.visible = config["body"] != ""
	else:
		body_label.visible = false

	if config.has("progress_value") and config.has("progress_max"):
		progress_bar.max_value = config["progress_max"]
		progress_bar.value = config["progress_value"]
		progress_bar.visible = true
	else:
		progress_bar.visible = false

	if config.has("action_text") and config.has("action_callback"):
		if _connected_action.is_valid() and action_button.pressed.is_connected(_connected_action):
			action_button.pressed.disconnect(_connected_action)
		_connected_action = config["action_callback"]
		action_button.text = config["action_text"]
		if not action_button.pressed.is_connected(_connected_action):
			action_button.pressed.connect(_connected_action)
		action_button.visible = true
		if config.has("action_disabled"):
			action_button.disabled = config["action_disabled"]
	else:
		if _connected_action.is_valid() and action_button.pressed.is_connected(_connected_action):
			action_button.pressed.disconnect(_connected_action)
		_connected_action = Callable()
		action_button.visible = false

	if config.has("footer") and config["footer"] != "":
		footer_label.text = config["footer"]
		footer_label.visible = true
	else:
		footer_label.visible = false

	var variant: String = config.get("style_variant", "default")
	_apply_style(variant)

func get_body_container() -> VBoxContainer:
	return body_container

func _apply_style(variant: String) -> void:
	var colors: Dictionary = STYLE_COLORS.get(variant, STYLE_COLORS["default"])
	var style := StyleBoxFlat.new()
	style.bg_color = colors["bg"]
	style.border_color = colors["border"]
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
