extends Control
## ExpeditionSelectPanel -- modal that lets the player choose which expedition to run.
##
## Loads expedition definitions from module data, displays each as a card with
## name, description, difficulty, encounter count, and rewards preview.
## Greyed-out expeditions above the player's growth stage.

signal closed
signal expedition_selected(expedition_data: Dictionary)
signal expedition_completed(expedition_id: String)

const ExpeditionRunnerScript := preload("res://scripts/systems/expedition_runner.gd")
const ExpeditionPanelScene := preload("res://scenes/ui/expedition_panel.tscn")
const CARD_SCENE := preload("res://scenes/ui/card.tscn")

var _expeditions: Array = []
var _encounters_data: Dictionary = {}
var _growth_stage: String = "tiny_pup"
var _module_id: String = ""
var _closing := false

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $Dimmer/Panel
@onready var title_label: Label = $Dimmer/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $Dimmer/Panel/VBox/SubtitleLabel
@onready var card_container: VBoxContainer = $Dimmer/Panel/VBox/Scroll/Cards
@onready var close_btn: Button = $Dimmer/Panel/VBox/CloseButton

## Growth stage display names.
const STAGE_DISPLAY_NAMES := {
	"tiny_pup": "Tiny Pup",
	"young_pup": "Young Pup",
	"brave_dog": "Brave Dog",
	"wise_dog": "Wise Dog",
	"elder_guide": "Elder Guide",
	"ascended_guide": "Ascended Guide",
	"mythic_guardian": "Mythic Guardian",
}


# =========================================================================
#  Configuration
# =========================================================================

## options keys:
##   module_id       -- module to load expeditions from (default "home_forest")
##   expeditions     -- (optional) pre-loaded Array of expedition dicts
##   encounters_data -- (optional) pre-loaded encounters dict
func configure(options: Dictionary = {}) -> void:
	_module_id = str(options.get("module_id", "home_forest"))
	_growth_stage = GameState.get_growth_stage()

	# Load expeditions from module data or use provided.
	if options.has("expeditions") and options["expeditions"] is Array:
		_expeditions = options["expeditions"]
	else:
		var exp_data = ModuleRegistry.get_content(_module_id, "expeditions")
		if exp_data is Dictionary:
			_expeditions = exp_data.get("expeditions", [])
		else:
			_expeditions = []

	# Load encounters data.
	if options.has("encounters_data") and options["encounters_data"] is Dictionary:
		_encounters_data = options["encounters_data"]
	else:
		var enc_data = ModuleRegistry.get_content(_module_id, "encounters")
		if enc_data is Dictionary:
			_encounters_data = enc_data
		else:
			_encounters_data = {}

	if is_node_ready():
		_refresh()


# =========================================================================
#  Lifecycle
# =========================================================================

func _ready() -> void:
	close_btn.pressed.connect(_on_close_pressed)
	_refresh()
	ModalAnimator.animate_open(dimmer, panel)


func _refresh() -> void:
	title_label.text = "Expeditions"
	subtitle_label.text = "Choose an expedition to embark on."

	# Clear old cards.
	for child in card_container.get_children():
		child.queue_free()

	if _expeditions.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No expeditions available."
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_container.add_child(empty_label)
		return

	for expedition in _expeditions:
		if not expedition is Dictionary:
			continue
		_build_expedition_card(expedition)


# =========================================================================
#  Card building
# =========================================================================

func _build_expedition_card(expedition: Dictionary) -> void:
	var exp_name: String = str(expedition.get("name", "Unknown Expedition"))
	var description: String = str(expedition.get("description", ""))
	var min_stage: String = str(expedition.get("min_growth_stage", "tiny_pup"))
	var count_cfg: Dictionary = expedition.get("encounter_count", {})
	var count_min := int(count_cfg.get("min", 3))
	var count_max := int(count_cfg.get("max", count_min))
	var rewards: Dictionary = expedition.get("completion_rewards", {})
	var xp_mult: float = float(rewards.get("xp_multiplier", 1.0))
	var loot_table: String = str(rewards.get("bonus_loot_table", ""))

	var meets_requirement: bool = ExpeditionRunnerScript.stage_meets_requirement(
		_growth_stage, min_stage
	)

	# Card container.
	var card_panel := PanelContainer.new()
	card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := _make_card_style(meets_requirement)
	card_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card_panel.add_child(vbox)

	# Title row.
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	vbox.add_child(title_row)

	var name_label := Label.new()
	name_label.text = exp_name
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not meets_requirement:
		name_label.modulate = Color(0.6, 0.6, 0.6)
	title_row.add_child(name_label)

	var stage_label := Label.new()
	stage_label.text = _stage_display(min_stage)
	stage_label.add_theme_font_size_override("font_size", 14)
	stage_label.modulate = Color(0.5, 0.5, 0.5) if meets_requirement else Color(0.8, 0.3, 0.3)
	title_row.add_child(stage_label)

	# Description.
	var desc_label := Label.new()
	desc_label.text = description
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not meets_requirement:
		desc_label.modulate = Color(0.6, 0.6, 0.6)
	vbox.add_child(desc_label)

	# Details row.
	var details_row := HBoxContainer.new()
	details_row.add_theme_constant_override("separation", 16)
	vbox.add_child(details_row)

	var count_label := Label.new()
	if count_min == count_max:
		count_label.text = "Encounters: %d" % count_min
	else:
		count_label.text = "Encounters: %d-%d" % [count_min, count_max]
	count_label.add_theme_font_size_override("font_size", 14)
	if not meets_requirement:
		count_label.modulate = Color(0.6, 0.6, 0.6)
	details_row.add_child(count_label)

	if xp_mult > 1.0:
		var mult_label := Label.new()
		mult_label.text = "XP: x%.1f" % xp_mult
		mult_label.add_theme_font_size_override("font_size", 14)
		mult_label.modulate = Color(0.2, 0.6, 0.3) if meets_requirement else Color(0.6, 0.6, 0.6)
		details_row.add_child(mult_label)

	if not loot_table.is_empty():
		var loot_label := Label.new()
		loot_label.text = "Bonus Loot"
		loot_label.add_theme_font_size_override("font_size", 14)
		loot_label.modulate = Color(0.7, 0.55, 0.2) if meets_requirement else Color(0.6, 0.6, 0.6)
		details_row.add_child(loot_label)

	# Start button.
	var start_btn := Button.new()
	start_btn.custom_minimum_size = Vector2(0, 44)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if meets_requirement:
		start_btn.text = "Start Expedition"
		start_btn.pressed.connect(_on_expedition_start.bind(expedition))
	else:
		start_btn.text = "Requires %s" % _stage_display(min_stage)
		start_btn.disabled = true
	vbox.add_child(start_btn)

	card_container.add_child(card_panel)


# =========================================================================
#  Start expedition
# =========================================================================

func _on_expedition_start(expedition: Dictionary) -> void:
	expedition_selected.emit(expedition)

	# Open the expedition panel.
	var exp_panel: Control = ExpeditionPanelScene.instantiate()
	exp_panel.configure({
		"expedition_data": expedition,
		"encounters_data": _encounters_data,
		"growth_stage": _growth_stage,
	})

	# Close this panel first, then show the expedition panel.
	_closing = true
	ModalAnimator.animate_close(dimmer, panel, func():
		# Add expedition panel to the same parent.
		var parent_node = get_parent()
		if parent_node:
			parent_node.add_child(exp_panel)
			# Forward signals.
			exp_panel.closed.connect(func():
				closed.emit()
			)
			exp_panel.expedition_completed.connect(func(eid: String):
				expedition_completed.emit(eid)
			)
		queue_free()
	)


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

func _stage_display(stage_id: String) -> String:
	return str(STAGE_DISPLAY_NAMES.get(stage_id, stage_id.capitalize()))


func _make_card_style(enabled: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	if enabled:
		s.bg_color = Color(1.0, 0.98, 0.94)
		s.border_color = Color(0.77, 0.66, 0.51)
	else:
		s.bg_color = Color(0.92, 0.91, 0.89)
		s.border_color = Color(0.75, 0.75, 0.73)
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s
