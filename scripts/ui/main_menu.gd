extends Control

signal start_requested
signal continue_requested

@onready var continue_button: Button = $Margin/Panel/VBox/ContinueButton
@onready var module_status_label: Label = $Margin/Panel/VBox/ModuleStatusLabel

func _ready() -> void:
	continue_button.disabled = not SaveSystem.has_save()
	module_status_label.text = "Loaded modules: %d" % ModuleRegistry.modules.size()
	$Margin/Panel/VBox/StartButton.pressed.connect(_on_start_button_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)

func _on_start_button_pressed() -> void:
	emit_signal("start_requested")

func _on_continue_button_pressed() -> void:
	emit_signal("continue_requested")
