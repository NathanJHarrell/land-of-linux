extends Control

signal closed

const CARD_SCENE := preload("res://scenes/ui/card.tscn")

## Rarity tier display colors for badge text coloring.
const RARITY_BADGE_COLORS := {
	"common": Color(0.86, 0.91, 0.94),
	"rare": Color(0.42, 0.58, 0.88),
	"legendary": Color(0.88, 0.72, 0.18),
	"mythic": Color(0.68, 0.30, 0.82),
}

var _closing := false

@onready var tools_cards: VBoxContainer = $Dimmer/Panel/VBox/CardsScroll/SectionVBox/ToolsCards
@onready var materials_cards: VBoxContainer = $Dimmer/Panel/VBox/CardsScroll/SectionVBox/MaterialsCards
@onready var tokens_cards: VBoxContainer = $Dimmer/Panel/VBox/CardsScroll/SectionVBox/TokensCards
@onready var cosmetics_cards: VBoxContainer = $Dimmer/Panel/VBox/CardsScroll/SectionVBox/CosmeticsCards

func _item_registry() -> Node:
	return get_node_or_null("/root/ItemRegistry")

func _add_simple_card(container: VBoxContainer, title: String, style_variant: String) -> void:
	var card: UICard = CARD_SCENE.instantiate()
	card.configure({
		"title": title,
		"style_variant": style_variant,
	})
	container.add_child(card)

func configure(_options: Dictionary = {}) -> void:
	if is_node_ready():
		_refresh()

func _ready() -> void:
	$Dimmer/Panel/VBox/CloseButton.pressed.connect(_on_close_button_pressed)
	_refresh()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _refresh() -> void:
	_rebuild_cards()

func _rebuild_cards() -> void:
	for container in [tools_cards, materials_cards, tokens_cards, cosmetics_cards]:
		for child in container.get_children():
			child.queue_free()

	_build_tools_section()
	_build_materials_section()
	_build_tokens_section()
	_build_cosmetics_section()


# ── Tools Tab ────────────────────────────────────────────────────────────────

func _build_tools_section() -> void:
	var item_registry := _item_registry()
	if item_registry == null:
		_add_simple_card(tools_cards, "Item registry unavailable.", "default")
		return
	var tool_items: Array = item_registry.call("get_items_by_type", "tool")
	var inventory: Dictionary = GameState.get_inventory()
	var unlocked_commands: Array = GameState.profile.get("unlocked_commands", [])

	# Group tools by skill
	var by_skill: Dictionary = {}  # skill_id -> Array of tool dicts
	for item_def in tool_items:
		var command_id := str(item_def.get("command", ""))
		var item_id := str(item_def.get("id", ""))
		# Only show tools for unlocked commands or items in inventory
		if not unlocked_commands.has(command_id) and int(inventory.get(item_id, 0)) <= 0:
			continue
		var skill_id := str(item_def.get("skill", ThemeManager.get_command_skill(command_id)))
		if skill_id.is_empty():
			skill_id = "other"
		if not by_skill.has(skill_id):
			by_skill[skill_id] = []
		by_skill[skill_id].append(item_def)

	if by_skill.is_empty():
		_add_simple_card(tools_cards, "No tools collected yet.", "rarity_common")
		return

	# Sort skill groups alphabetically
	var skill_ids := by_skill.keys()
	skill_ids.sort()

	for skill_id in skill_ids:
		# Add a skill group header card
		var skill_display := str(skill_id).capitalize()
		var skill_color := ThemeManager.get_skill_color(str(skill_id))
		var header_card: UICard = CARD_SCENE.instantiate()
		header_card.configure({
			"title": skill_display,
			"style_variant": "default",
		})
		var title_label: Label = header_card.get_node_or_null("Margin/VBox/TitleRow/TitleLabel")
		if title_label:
			title_label.add_theme_color_override("font_color", skill_color)
		tools_cards.add_child(header_card)

		var tools_in_skill: Array = by_skill[skill_id]
		for item_def in tools_in_skill:
			tools_cards.add_child(_build_tool_card(item_def))


func _build_tool_card(item_def: Dictionary) -> UICard:
	var item_id := str(item_def.get("id", ""))
	var command_id := str(item_def.get("command", ""))
	var rarity := GameState.get_command_rarity(command_id) if not command_id.is_empty() else str(item_def.get("rarity", "common"))
	var fantasy_name := ThemeManager.get_command_fantasy_name(command_id) if not command_id.is_empty() else str(item_def.get("name", item_id))
	var item_name := str(item_def.get("name", fantasy_name))
	var desc := str(item_def.get("description", ""))
	var skill_id := str(item_def.get("skill", ThemeManager.get_command_skill(command_id)))

	var title_text := "%s (%s)" % [fantasy_name, command_id] if not command_id.is_empty() else item_name
	var body_parts: Array[String] = []
	if not desc.is_empty():
		body_parts.append(desc)
	if not skill_id.is_empty():
		body_parts.append("Skill: %s" % skill_id.capitalize())

	var card: UICard = CARD_SCENE.instantiate()
	card.configure({
		"title": title_text,
		"badge": UIConstants.rarity_badge(rarity),
		"body": "\n".join(body_parts),
		"style_variant": "rarity_%s" % rarity,
	})
	return card


# ── Materials Tab ────────────────────────────────────────────────────────────

func _build_materials_section() -> void:
	var item_registry := _item_registry()
	if item_registry == null:
		_add_simple_card(materials_cards, "Item registry unavailable.", "default")
		return
	var material_items: Array = item_registry.call("get_items_by_type", "material")
	var inventory: Dictionary = GameState.get_inventory()
	var any_materials := false

	# Also show purple modules from currencies
	var purple_count := GameState.get_purple_module_count()
	if purple_count > 0:
		var purple_def: Dictionary = item_registry.call("get_item", "purple_module")
		var purple_name := str(purple_def.get("name", "Purple Module")) if not purple_def.is_empty() else "Purple Module"
		var purple_desc := str(purple_def.get("description", "A rare crafting module used at the Command Workshop."))
		var card: UICard = CARD_SCENE.instantiate()
		card.configure({
			"title": "%s x%d" % [purple_name, purple_count],
			"body": purple_desc,
			"style_variant": "rarity_rare",
		})
		materials_cards.add_child(card)
		any_materials = true

	for item_def in material_items:
		var mat_id := str(item_def.get("id", ""))
		if mat_id == "purple_module":
			continue  # Already handled above
		var amount := int(inventory.get(mat_id, 0))
		if amount <= 0:
			continue
		var mat_name := str(item_def.get("name", mat_id))
		var mat_desc := str(item_def.get("description", ""))
		var zone := str(item_def.get("zone", ""))
		var body_parts: Array[String] = []
		if not mat_desc.is_empty():
			body_parts.append(mat_desc)
		if not zone.is_empty():
			body_parts.append("Zone: %s" % zone.replace("_", " ").capitalize())

		var card: UICard = CARD_SCENE.instantiate()
		card.configure({
			"title": "%s x%d" % [mat_name, amount],
			"body": "\n".join(body_parts),
			"style_variant": "default",
		})
		materials_cards.add_child(card)
		any_materials = true

	if not any_materials:
		_add_simple_card(materials_cards, "No materials collected yet.", "default")


# ── Tokens Tab ───────────────────────────────────────────────────────────────

func _build_tokens_section() -> void:
	var item_registry := _item_registry()
	if item_registry == null:
		_add_simple_card(tokens_cards, "Item registry unavailable.", "default")
		return
	var token_items: Array = item_registry.call("get_items_by_type", "token")
	var any_tokens := false

	# Show boss tokens from GameState's boss_tokens dict
	var boss_tokens: Dictionary = GameState.profile.get("boss_tokens", {})
	for boss_id in boss_tokens.keys():
		var count := int(boss_tokens[boss_id])
		if count <= 0:
			continue
		# Try to find a matching token item definition
		var token_def := _find_token_for_boss(boss_id, token_items)
		var token_name := str(token_def.get("name", "%s Token" % boss_id.replace("_", " ").capitalize()))
		var token_desc := str(token_def.get("description", "A trophy from defeating %s." % boss_id.replace("_", " ").capitalize()))

		var card: UICard = CARD_SCENE.instantiate()
		card.configure({
			"title": "%s x%d" % [token_name, count],
			"body": token_desc,
			"style_variant": "rarity_legendary",
		})
		tokens_cards.add_child(card)
		any_tokens = true

	if not any_tokens:
		_add_simple_card(tokens_cards, "No boss tokens collected yet.", "default")


func _find_token_for_boss(boss_id: String, token_items: Array[Dictionary]) -> Dictionary:
	for token_def in token_items:
		if str(token_def.get("boss", "")) == boss_id:
			return token_def
		# Also match by id containing the boss name
		if str(token_def.get("id", "")).find(boss_id) != -1:
			return token_def
	# Fallback: check item registry for known token id patterns
	var item_registry := _item_registry()
	if item_registry == null:
		return {}
	var fallback: Dictionary = item_registry.call("get_item", "%s_token" % boss_id)
	if not fallback.is_empty():
		return fallback
	return item_registry.call("get_item", "tanglestack_token")


# ── Cosmetics Tab ────────────────────────────────────────────────────────────

func _build_cosmetics_section() -> void:
	var item_registry := _item_registry()
	if item_registry == null:
		_add_simple_card(cosmetics_cards, "Item registry unavailable.", "default")
		return
	var cosmetic_items: Array = item_registry.call("get_items_by_type", "cosmetic")
	var inventory: Dictionary = GameState.get_inventory()
	var any_cosmetics := false

	for item_def in cosmetic_items:
		var cos_id := str(item_def.get("id", ""))
		var amount := int(inventory.get(cos_id, 0))
		if amount <= 0:
			continue
		var cos_name := str(item_def.get("name", cos_id.replace("_", " ").capitalize()))
		var cos_desc := str(item_def.get("description", ""))

		var card: UICard = CARD_SCENE.instantiate()
		card.configure({
			"title": cos_name,
			"body": cos_desc,
			"style_variant": "current",
		})
		cosmetics_cards.add_child(card)
		any_cosmetics = true

	if not any_cosmetics:
		_add_simple_card(cosmetics_cards, "No cosmetics unlocked yet.", "default")


# ── Close / Input ────────────────────────────────────────────────────────────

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
