class_name ModalAnimator
extends RefCounted

const OPEN_DURATION := 0.2
const CLOSE_DURATION := 0.15

static func animate_open(dimmer: ColorRect, panel: Control) -> void:
	var target_alpha := dimmer.color.a
	dimmer.color.a = 0.0
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.95, 0.95)
	panel.pivot_offset = panel.size / 2.0

	var tween := dimmer.create_tween()
	tween.set_parallel(true)
	tween.tween_property(dimmer, "color:a", target_alpha, OPEN_DURATION)
	tween.tween_property(panel, "modulate:a", 1.0, OPEN_DURATION)
	tween.tween_property(panel, "scale", Vector2.ONE, OPEN_DURATION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

static func animate_close(dimmer: ColorRect, panel: Control, on_complete: Callable) -> void:
	var tween := dimmer.create_tween()
	tween.set_parallel(true)
	tween.tween_property(dimmer, "color:a", 0.0, CLOSE_DURATION)
	tween.tween_property(panel, "modulate:a", 0.0, CLOSE_DURATION)
	tween.tween_property(panel, "scale", Vector2(0.95, 0.95), CLOSE_DURATION).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(on_complete)
