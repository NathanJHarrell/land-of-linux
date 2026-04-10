class_name UIConstants
extends RefCounted

const ICON_LABELS := {
	"pwd": "Compass",
	"ls": "Lantern",
	"cd": "Door",
	"mv": "Crate"
}

const ICON_TEXTURES := {
	"pwd": preload("res://assets/ui/command_compass.svg"),
	"ls": preload("res://assets/ui/command_lantern.svg"),
	"cd": preload("res://assets/ui/command_door.svg"),
	"mv": preload("res://assets/ui/command_crate.svg")
}

const DIMMER_COLOR := Color(0.14, 0.11, 0.08, 0.65)

const RARITY_COLORS := {
	"mythic": {"bg": Color(0.90, 0.78, 0.95), "border": Color(0.58, 0.24, 0.72)},
	"legendary": {"bg": Color(0.98, 0.91, 0.62), "border": Color(0.78, 0.56, 0.12)},
	"rare": {"bg": Color(0.83, 0.78, 0.95), "border": Color(0.42, 0.31, 0.72)},
	"common": {"bg": Color(0.86, 0.91, 0.94), "border": Color(0.38, 0.48, 0.56)}
}

static func rarity_badge(rarity: String) -> String:
	match rarity:
		"mythic":
			return "Mythic"
		"legendary":
			return "Legendary"
		"rare":
			return "Rare"
		_:
			return "Common"

static func make_rarity_style(rarity: String) -> StyleBoxFlat:
	var colors: Dictionary = RARITY_COLORS.get(rarity, RARITY_COLORS.get("common"))
	return make_card_style(colors.get("bg"), colors.get("border"))

static func make_card_style(bg: Color, border: Color, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.content_margin_left = 12
	style.content_margin_top = 10
	style.content_margin_right = 12
	style.content_margin_bottom = 10
	return style

static func make_command_button(cmd_id: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = "%s  %s" % [ICON_LABELS.get(cmd_id, "Icon"), cmd_id]
	button.icon = ICON_TEXTURES.get(cmd_id)
	button.custom_minimum_size = Vector2(152, 60)
	button.tooltip_text = "Use %s from inventory" % ICON_LABELS.get(cmd_id, cmd_id)
	button.pressed.connect(callback)
	return button
