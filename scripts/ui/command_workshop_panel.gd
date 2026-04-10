extends Control

signal closed

const CARD_SCENE := preload("res://scenes/ui/card.tscn")

const HELPER_EFFECTS := {
	"pwd": {
		"common": "Shows the current path.",
		"rare": "Adds a path-glow hint after use.",
		"legendary": "Adds a path-glow hint and objective nudge after use.",
		"mythic": "Adds path-glow, objective nudge, and auto-hint after use."
	},
	"ls": {
		"common": "Lists what is inside the current folder.",
		"rare": "Formats list results more clearly for quick reading.",
		"legendary": "Formats list results clearly and adds stronger helper previews.",
		"mythic": "Formats list results clearly, adds previews, and auto-hints."
	},
	"cd": {
		"common": "Changes to the chosen directory.",
		"rare": "Shows richer directory helper labels and previews.",
		"legendary": "Keeps stronger directory helpers ready across the terminal UI.",
		"mythic": "Keeps strongest directory helpers ready with auto-hint."
	},
	"mv": {
		"common": "Moves one target to a new location.",
		"rare": "Makes move shortcuts and previews easier to access.",
		"legendary": "Keeps the strongest move shortcuts ready in repeat encounters.",
		"mythic": "Keeps move shortcuts ready with auto-hint in all encounters."
	}
}

var _closing := false

@onready var resources_label: Label = $Dimmer/Panel/VBox/ResourcesLabel
@onready var status_label: Label = $Dimmer/Panel/VBox/StatusLabel
@onready var command_cards: VBoxContainer = $Dimmer/Panel/VBox/CardsScroll/CommandCards

func configure(_options: Dictionary = {}) -> void:
	if is_node_ready():
		_refresh()

func _ready() -> void:
	$Dimmer/Panel/VBox/CloseButton.pressed.connect(_on_close_button_pressed)
	GameState.profile_changed.connect(_refresh)
	_refresh()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _refresh() -> void:
	resources_label.text = "Purple Modules: %d | Tanglestack Tokens: %d" % [
		GameState.get_purple_module_count(),
		GameState.get_boss_token_count("old_tanglestack")
	]

	for child in command_cards.get_children():
		child.queue_free()

	for command_id in GameState.profile.get("unlocked_commands", []):
		command_cards.add_child(_build_command_card(str(command_id)))

func _build_command_card(command_id: String) -> UICard:
	var rarity := GameState.get_command_rarity(command_id)
	var upgrade_info := GameState.get_command_upgrade_info(command_id, "old_tanglestack")
	var fantasy_name := ThemeManager.get_command_fantasy_name(command_id)
	var skill_id := ThemeManager.get_command_skill(command_id)
	var skill_color := ThemeManager.get_skill_color(skill_id)

	# Title: fantasy name + command name, colored by skill
	var title_text := "%s (%s)" % [fantasy_name, command_id]
	if not skill_id.is_empty():
		title_text += " - %s" % skill_id.capitalize()

	var body_text := "Current helper effect: %s" % _effect_text(command_id, rarity)
	var action_text := ""
	var action_disabled := true
	var footer := ""

	if not bool(upgrade_info.get("ok", false)) and str(upgrade_info.get("reason", "")) == "maxed":
		footer = "This command is already at its highest rarity (Mythic)."
		action_text = "Maxed"
		action_disabled = true
	else:
		var next_rarity := str(upgrade_info.get("next_rarity", rarity))
		var needed_modules := int(upgrade_info.get("purple_modules", 0))
		var needed_tokens := int(upgrade_info.get("boss_tokens", 0))

		footer = "Next helper effect: %s" % _effect_text(command_id, next_rarity)

		# Build clear requirement text
		var req_parts: Array[String] = []
		if needed_modules > 0:
			req_parts.append("%d Purple Module%s" % [needed_modules, "" if needed_modules == 1 else "s"])
		if needed_tokens > 0:
			req_parts.append("%d Tanglestack Token%s" % [needed_tokens, "" if needed_tokens == 1 else "s"])

		var cost_text := " + ".join(req_parts) if not req_parts.is_empty() else "Free"

		action_text = "Upgrade to %s | Needs %s" % [
			UIConstants.rarity_badge(next_rarity),
			cost_text
		]
		action_disabled = not bool(upgrade_info.get("ok", false))

	var card: UICard = CARD_SCENE.instantiate()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.configure({
		"title": title_text,
		"badge": UIConstants.rarity_badge(rarity),
		"body": body_text,
		"footer": footer,
		"action_text": action_text,
		"action_callback": _on_upgrade_pressed.bind(command_id),
		"action_disabled": action_disabled,
		"style_variant": "rarity_%s" % rarity,
	})
	var title_label: Label = card.get_node_or_null("Margin/VBox/TitleRow/TitleLabel")
	if title_label:
		title_label.add_theme_color_override("font_color", skill_color)
	return card

func _on_upgrade_pressed(command_id: String) -> void:
	var result := GameState.upgrade_command_rarity(command_id, "old_tanglestack")
	status_label.text = str(result.get("message", "Upgrade attempt complete."))
	_refresh()

func _effect_text(command_id: String, rarity: String) -> String:
	var effects: Dictionary = HELPER_EFFECTS.get(command_id, {})
	if effects.has(rarity):
		return str(effects[rarity])
	# For commands not in the predefined list, provide a generic description
	match rarity:
		"common":
			return "Standard helper effect."
		"rare":
			return "Enhanced helper hints and previews."
		"legendary":
			return "Strong helper hints with persistent previews."
		"mythic":
			return "Maximum helper power with auto-hints."
		_:
			return "No helper effect defined."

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
