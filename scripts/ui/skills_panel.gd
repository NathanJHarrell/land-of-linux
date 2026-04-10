extends Control

signal closed

const CARD_SCENE := preload("res://scenes/ui/card.tscn")

const SKILL_ORDER := ["pathfinding", "scouting", "construction", "crafting"]

const SKILL_DISPLAY_NAMES := {
	"pathfinding": "Pathfinding",
	"scouting": "Scouting",
	"construction": "Construction",
	"crafting": "Crafting",
}

const SKILL_DESCRIPTIONS := {
	"pathfinding": "Knowing where you are and moving around. Commands: pwd, cd",
	"scouting": "Seeing what's around you. Commands: ls, find",
	"construction": "Creating and copying things. Commands: touch, mkdir, cp, echo",
	"crafting": "Moving, removing, reshaping. Commands: mv, rm, rmdir, ln",
}

## Growth stage thresholds for progress bar (sorted ascending for next-threshold lookup)
const GROWTH_STAGE_THRESHOLDS := [
	{ "min": 0,    "id": "tiny_pup",        "title": "Tiny Pup" },
	{ "min": 21,   "id": "young_pup",       "title": "Young Pup" },
	{ "min": 61,   "id": "brave_dog",       "title": "Brave Dog" },
	{ "min": 151,  "id": "wise_dog",        "title": "Wise Dog" },
	{ "min": 301,  "id": "elder_guide",     "title": "Elder Guide" },
	{ "min": 500,  "id": "ascended_guide",  "title": "Ascended Guide" },
	{ "min": 1000, "id": "mythic_guardian", "title": "Mythic Guardian" },
]

var _closing := false

@onready var ascension_label: Label = $Dimmer/Panel/VBox/AscensionLabel
@onready var ascension_bar: ProgressBar = $Dimmer/Panel/VBox/AscensionBar
@onready var skill_cards: GridContainer = $Dimmer/Panel/VBox/Tabs/Overview/OverviewVBox/SkillCards
@onready var milestone_cards: VBoxContainer = $Dimmer/Panel/VBox/Tabs/Milestones/MilestoneCards
@onready var history_cards: VBoxContainer = $Dimmer/Panel/VBox/Tabs/History/HistoryCards
@onready var title_cards: VBoxContainer = $Dimmer/Panel/VBox/Tabs/Titles/TitleCards

func configure(_options: Dictionary = {}) -> void:
	if is_node_ready():
		_refresh()

func _ready() -> void:
	$Dimmer/Panel/VBox/CloseButton.pressed.connect(_on_close_button_pressed)
	_refresh()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _refresh() -> void:
	_clear_children(skill_cards)
	_clear_children(milestone_cards)
	_clear_children(history_cards)
	_clear_children(title_cards)

	for skill_id in SKILL_ORDER:
		skill_cards.add_child(_build_skill_card(skill_id))
		milestone_cards.add_child(_build_milestone_card(skill_id))

	_refresh_growth_stage()
	_build_history_cards()
	_build_title_cards()


# ── Skill Cards (Overview Tab) ───────────────────────────────────────────────

func _build_skill_card(skill_id: String) -> UICard:
	var card: UICard = CARD_SCENE.instantiate()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var data := GameState.get_skill_data(skill_id)
	var level := int(data.get("level", 1))
	var current_xp := int(data.get("current_xp", 0))
	var xp_to_next := int(data.get("xp_to_next", 50))

	var display_name: String = SKILL_DISPLAY_NAMES.get(skill_id, skill_id.capitalize())
	var description: String = SKILL_DESCRIPTIONS.get(skill_id, "")
	var badge_text := _growth_stage_badge_for_level(level)

	card.configure({
		"title": display_name,
		"badge": badge_text,
		"body": "Level %d  --  %d / %d XP\n%s" % [level, current_xp, xp_to_next, description],
		"progress_value": current_xp,
		"progress_max": xp_to_next,
	})

	# Color the title label with the skill color
	var skill_color := ThemeManager.get_skill_color(skill_id)
	var title_label: Label = card.get_node_or_null("Margin/VBox/TitleRow/TitleLabel")
	if title_label:
		title_label.add_theme_color_override("font_color", skill_color)

	return card


func _growth_stage_badge_for_level(level: int) -> String:
	# Return a per-skill badge based on the individual skill level thresholds
	if level >= 999:
		return "Mythic"
	if level >= 499:
		return "Legend"
	if level >= 99:
		return "Master"
	if level >= 50:
		return "Journeyman"
	if level >= 25:
		return "Apprentice"
	return "Novice"


# ── Growth Stage (Ascension Section) ─────────────────────────────────────────

func _refresh_growth_stage() -> void:
	var total_level := GameState.get_total_level()
	var stage_id := GameState.get_growth_stage()
	var stage_title := _get_stage_title(stage_id)

	# Find current and next threshold for progress bar
	var current_min := 0
	var next_min := 0
	for i in range(GROWTH_STAGE_THRESHOLDS.size()):
		var entry: Dictionary = GROWTH_STAGE_THRESHOLDS[i]
		if entry["id"] == stage_id:
			current_min = int(entry["min"])
			# Next threshold is the one after this in the ascending list
			if i + 1 < GROWTH_STAGE_THRESHOLDS.size():
				next_min = int(GROWTH_STAGE_THRESHOLDS[i + 1]["min"])
			else:
				next_min = 0  # Already at max stage
			break

	ascension_label.text = "Growth Stage: %s  --  Total Level %d" % [stage_title, total_level]

	if next_min > 0:
		# Show progress toward next stage
		ascension_bar.min_value = current_min
		ascension_bar.max_value = next_min
		ascension_bar.value = total_level
	else:
		# Max stage reached — full bar
		ascension_bar.min_value = 0
		ascension_bar.max_value = 1
		ascension_bar.value = 1
	ascension_bar.show_percentage = false


func _get_stage_title(stage_id: String) -> String:
	for entry in GROWTH_STAGE_THRESHOLDS:
		if entry["id"] == stage_id:
			return str(entry["title"])
	return stage_id.capitalize()


# ── Milestones Tab ────────────────────────────────────────────────────────────

func _build_milestone_card(skill_id: String) -> UICard:
	var card: UICard = CARD_SCENE.instantiate()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var display_name: String = SKILL_DISPLAY_NAMES.get(skill_id, skill_id.capitalize())
	var level := GameState.get_skill_level(skill_id)
	var milestones: Dictionary = GameState.SKILL_MILESTONES.get(skill_id, {})

	# Collect and sort milestone levels
	var milestone_levels: Array = []
	for key in milestones.keys():
		milestone_levels.append(int(key))
	milestone_levels.sort()

	var body_lines: Array[String] = []
	for mlevel in milestone_levels:
		var unlocks: Array = milestones.get(mlevel, [])
		for unlock in unlocks:
			var unlock_type: String = str(unlock.get("unlock_type", ""))
			var unlock_id: String = str(unlock.get("unlock_id", ""))
			var status := "LOCKED" if level < mlevel else "UNLOCKED"
			var unlock_display := _format_milestone_unlock(unlock_type, unlock_id)
			body_lines.append("Lv %d | %s | %s | %s" % [mlevel, unlock_type.to_upper(), unlock_display, status])

	card.configure({
		"title": "%s Milestones" % display_name,
		"body": "\n".join(body_lines) if not body_lines.is_empty() else "No milestones defined.",
	})

	# Color the title
	var skill_color := ThemeManager.get_skill_color(skill_id)
	var title_label: Label = card.get_node_or_null("Margin/VBox/TitleRow/TitleLabel")
	if title_label:
		title_label.add_theme_color_override("font_color", skill_color)

	return card


func _format_milestone_unlock(unlock_type: String, unlock_id: String) -> String:
	match unlock_type:
		"command":
			# Try to get the fantasy name for the command
			# unlock_id might be "pwd", "cd", "ls_l", "cd_shortcuts", "pushd_popd", etc.
			var fantasy := ThemeManager.get_command_fantasy_name(unlock_id)
			if fantasy != unlock_id:
				return "%s (%s)" % [fantasy, unlock_id]
			# For compound IDs like "cd_shortcuts" or "pushd_popd", show as-is
			return unlock_id.replace("_", " ").capitalize()
		"cosmetic":
			return unlock_id.replace("_", " ").capitalize()
		"cape":
			return unlock_id.replace("_", " ").capitalize()
		_:
			return unlock_id.replace("_", " ").capitalize()


# ── History Tab ───────────────────────────────────────────────────────────────

func _build_history_cards() -> void:
	var history: Array = GameState.get_history(20)
	if history.is_empty():
		var card: UICard = CARD_SCENE.instantiate()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.configure({
			"title": "No unlock history yet",
			"badge": "INFO",
			"body": "Play more quests, learn commands, and hit skill milestones to fill this codex."
		})
		history_cards.add_child(card)
		return

	for entry in history:
		history_cards.add_child(_build_history_entry_card(entry))


func _build_history_entry_card(entry: Dictionary) -> UICard:
	var card: UICard = CARD_SCENE.instantiate()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.configure({
		"title": str(entry.get("title", "History")),
		"badge": str(entry.get("kind", "info")).to_upper(),
		"body": str(entry.get("body", "")),
	})
	return card


# ── Titles Tab ────────────────────────────────────────────────────────────────

func _build_title_cards() -> void:
	var earned_titles: Array[String] = GameState.get_earned_titles()
	var active_title: String = GameState.get_active_title()

	if earned_titles.is_empty():
		var card: UICard = CARD_SCENE.instantiate()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.configure({
			"title": "No titles earned yet",
			"badge": "INFO",
			"body": "Level up skills and reach growth stages to earn titles."
		})
		title_cards.add_child(card)
		return

	# Active title card
	var active_card: UICard = CARD_SCENE.instantiate()
	active_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	active_card.configure({
		"title": "Active Title",
		"badge": active_title,
		"body": "Currently displaying: %s" % active_title,
		"style_variant": "current",
	})
	title_cards.add_child(active_card)

	# Group titles by type
	var growth_titles: Array[String] = []
	var skill_titles: Array[String] = []
	var achievement_titles: Array[String] = []

	# Build sets for classification
	var growth_title_set: Array[String] = []
	for value in GameState.GROWTH_STAGE_TITLES.values():
		growth_title_set.append(str(value))

	var achievement_title_set: Array[String] = []
	for threshold in GameState.ACHIEVEMENT_TITLE_THRESHOLDS:
		achievement_title_set.append(str(threshold["title"]))

	for title in earned_titles:
		if growth_title_set.has(title):
			growth_titles.append(title)
		elif achievement_title_set.has(title):
			achievement_titles.append(title)
		else:
			skill_titles.append(title)

	_add_title_group("Growth Stage Titles", growth_titles)
	_add_title_group("Per-Skill Titles", skill_titles)
	_add_title_group("Achievement Titles", achievement_titles)


func _add_title_group(group_name: String, titles: Array[String]) -> void:
	if titles.is_empty():
		return

	var card: UICard = CARD_SCENE.instantiate()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var body_lines: Array[String] = []
	for title in titles:
		body_lines.append("  %s" % title)

	card.configure({
		"title": group_name,
		"body": "\n".join(body_lines),
	})
	title_cards.add_child(card)


# ── Helpers ───────────────────────────────────────────────────────────────────

func _clear_children(container: Control) -> void:
	for child in container.get_children():
		child.queue_free()


# ── Close / Input ─────────────────────────────────────────────────────────────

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
