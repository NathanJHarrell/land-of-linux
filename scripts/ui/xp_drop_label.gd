extends Control
## Floating XP drop label — appears, floats upward, fades out, then frees itself.

@onready var label: Label = $Label


func show_drop(text: String, color: Color, start_position: Vector2) -> void:
	# Apply a slight random horizontal offset so stacked drops don't overlap perfectly
	var h_offset := randf_range(-20.0, 20.0)
	position = start_position + Vector2(h_offset, 0.0)

	label.text = text
	label.add_theme_color_override("font_color", color)

	modulate.a = 1.0

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 60.0, 1.2) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 0.0, 1.2) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.chain().tween_callback(queue_free)
