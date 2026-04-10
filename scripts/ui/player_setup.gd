extends Control

signal back_requested
signal setup_complete

const PRESENTATIONS := ["Male", "Female", "Other"]
const FUR_COLORS := ["Gold", "Silver", "Ash"]
const AGE_MODES := [
	{"label": "Young Explorer (4-7)", "value": "young_explorer"},
	{"label": "Terminal Trainee (8+)", "value": "terminal_trainee"},
]

@onready var name_input: LineEdit = $Margin/Panel/VBox/NameInput
@onready var presentation_button: OptionButton = $Margin/Panel/VBox/PresentationOption
@onready var fur_color_button: OptionButton = $Margin/Panel/VBox/FurColorOption
@onready var age_mode_button: OptionButton = $Margin/Panel/VBox/AgeModeOption
@onready var preview_label: Label = $Margin/Panel/VBox/PreviewLabel
@onready var path_preview_label: Label = $Margin/Panel/VBox/PathPreviewLabel

func _ready() -> void:
	for item in PRESENTATIONS:
		presentation_button.add_item(item)
	for item in FUR_COLORS:
		fur_color_button.add_item(item)
	for mode in AGE_MODES:
		age_mode_button.add_item(mode.label)
	presentation_button.select(0)
	fur_color_button.select(0)
	age_mode_button.select(0)

	name_input.placeholder_text = "Pup"
	name_input.text_changed.connect(_refresh_preview)
	presentation_button.item_selected.connect(_on_option_changed)
	fur_color_button.item_selected.connect(_on_option_changed)
	age_mode_button.item_selected.connect(_on_option_changed)
	$Margin/Panel/VBox/ButtonRow/BackButton.pressed.connect(_on_back_button_pressed)
	$Margin/Panel/VBox/ButtonRow/BeginButton.pressed.connect(_on_begin_button_pressed)
	_refresh_preview()

func _refresh_preview(_value = null) -> void:
	var player_name := name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Pup"

	var presentation := presentation_button.get_item_text(presentation_button.selected).to_lower()
	var fur_color := fur_color_button.get_item_text(fur_color_button.selected).to_lower()
	var age_mode_label := age_mode_button.get_item_text(age_mode_button.selected)
	preview_label.text = "Preview: %s | %s | %s fur | %s" % [player_name, presentation, fur_color, age_mode_label]
	path_preview_label.text = "Home path: /home/%s" % GameState.preview_username(player_name)

func _on_option_changed(_index: int) -> void:
	_refresh_preview()

func _on_back_button_pressed() -> void:
	emit_signal("back_requested")

func _on_begin_button_pressed() -> void:
	var player_name := name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Pup"

	var selected_age_mode: String = AGE_MODES[age_mode_button.selected].value
	GameState.set_age_mode(selected_age_mode)
	GameState.start_new_profile(
		player_name,
		presentation_button.get_item_text(presentation_button.selected).to_lower(),
		fur_color_button.get_item_text(fur_color_button.selected).to_lower()
	)
	emit_signal("setup_complete")
