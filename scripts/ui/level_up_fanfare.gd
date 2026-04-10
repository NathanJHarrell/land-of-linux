extends Control
## Full-screen level-up fanfare overlay.
## Shows the skill name, new level, and any milestone unlocks.

@onready var background: ColorRect = $Background
@onready var center: CenterContainer = $CenterContainer
@onready var panel: PanelContainer = $CenterContainer/Panel
@onready var skill_label: Label = $CenterContainer/Panel/VBox/SkillLabel
@onready var level_label: Label = $CenterContainer/Panel/VBox/LevelLabel
@onready var unlock_container: VBoxContainer = $CenterContainer/Panel/VBox/UnlockContainer
@onready var unlock_title: Label = $CenterContainer/Panel/VBox/UnlockContainer/UnlockTitle
@onready var unlock_description: Label = $CenterContainer/Panel/VBox/UnlockContainer/UnlockDescription
@onready var continue_button: Button = $CenterContainer/Panel/VBox/ContinueButton

signal dismissed


func _ready() -> void:
	continue_button.pressed.connect(_on_continue)


func show_fanfare(skill_id: String, new_level: int, unlocks: Array) -> void:
	# -- Skill name with skill color --
	var display_name := skill_id.capitalize()
	skill_label.text = display_name
	var skill_color := ThemeManager.get_skill_color(skill_id)
	skill_label.add_theme_color_override("font_color", skill_color)

	# -- Level text --
	level_label.text = "Level %d!" % new_level

	# -- Unlocks section --
	if unlocks.is_empty():
		unlock_container.visible = false
	else:
		unlock_container.visible = true
		unlock_title.text = "NEW UNLOCK!"
		var descriptions := PackedStringArray()
		for unlock in unlocks:
			if unlock is Dictionary:
				var unlock_text := ""
				var unlock_type: String = unlock.get("unlock_type", "")
				var unlock_id: String = unlock.get("unlock_id", "")
				match unlock_type:
					"command":
						var fantasy := ThemeManager.get_command_fantasy_name(unlock_id)
						unlock_text = "You learned %s (%s)!" % [unlock_id, fantasy]
					"cosmetic":
						unlock_text = "New cosmetic: %s!" % unlock_id.capitalize()
					"cape":
						unlock_text = "New cape: %s!" % unlock_id.capitalize()
					_:
						unlock_text = "Unlocked: %s" % unlock_id.capitalize()
				descriptions.append(unlock_text)
			elif unlock is String:
				descriptions.append(unlock)
		unlock_description.text = "\n".join(descriptions)

	# -- Animate in --
	background.modulate.a = 0.0
	panel.scale = Vector2(0.8, 0.8)
	panel.pivot_offset = panel.size / 2.0

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(background, "modulate:a", 1.0, 0.3) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.4) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

	# Auto-dismiss after 5 seconds
	get_tree().create_timer(5.0).timeout.connect(_on_continue, CONNECT_ONE_SHOT)


func _on_continue() -> void:
	if not is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_callback(_finish_dismiss)


func _finish_dismiss() -> void:
	dismissed.emit()
	queue_free()
