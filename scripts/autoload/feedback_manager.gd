extends Node
## FeedbackManager — central autoload that listens to GameState signals
## and spawns floating XP drops, level-up fanfare, and loot notifications.

const XPDropLabelScene := preload("res://scenes/ui/xp_drop_label.tscn")
const LevelUpFanfareScene := preload("res://scenes/ui/level_up_fanfare.tscn")

## Queue of pending level-up fanfares (each entry is a Dictionary with
## keys: skill_id, new_level, unlocks).
var _level_up_queue: Array[Dictionary] = []
var _fanfare_active := false


func _ready() -> void:
	GameState.xp_awarded.connect(_on_xp_awarded)
	GameState.level_up.connect(_on_level_up)


# ── XP Drops ────────────────────────────────────────────────────────────────

func show_xp_drop(skill_id: String, amount: int) -> void:
	var drop: Control = XPDropLabelScene.instantiate()
	_get_overlay().add_child(drop)

	var display_name := skill_id.capitalize()
	var text := "+%d %s XP" % [amount, display_name]
	var color := ThemeManager.get_skill_color(skill_id)

	# Position near center-bottom of the viewport
	var vp_size := get_viewport().get_visible_rect().size
	var start_pos := Vector2(vp_size.x / 2.0 - 100.0, vp_size.y * 0.75)

	drop.show_drop(text, color, start_pos)


# ── Level-Up Fanfare ────────────────────────────────────────────────────────

func show_level_up(skill_id: String, new_level: int, unlocks: Array) -> void:
	_level_up_queue.append({
		"skill_id": skill_id,
		"new_level": new_level,
		"unlocks": unlocks,
	})
	_try_show_next_fanfare()


func _try_show_next_fanfare() -> void:
	if _fanfare_active or _level_up_queue.is_empty():
		return

	_fanfare_active = true
	var entry: Dictionary = _level_up_queue.pop_front()

	var fanfare: Control = LevelUpFanfareScene.instantiate()
	_get_overlay().add_child(fanfare)
	fanfare.dismissed.connect(_on_fanfare_dismissed)
	fanfare.show_fanfare(entry["skill_id"], entry["new_level"], entry["unlocks"])


func _on_fanfare_dismissed() -> void:
	_fanfare_active = false
	_try_show_next_fanfare()


# ── Loot Drops ──────────────────────────────────────────────────────────────

func show_loot_drop(items: Array) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var base_pos := Vector2(vp_size.x / 2.0 - 100.0, vp_size.y * 0.65)

	for i in items.size():
		var drop: Control = XPDropLabelScene.instantiate()
		_get_overlay().add_child(drop)

		var item_text := ""
		if items[i] is Dictionary:
			var item_name: String = items[i].get("name", items[i].get("id", items[i].get("item_id", "Item")))
			var qty: int = items[i].get("quantity", items[i].get("qty", 1))
			if qty > 1:
				item_text = "+%d %s" % [qty, item_name]
			else:
				item_text = "+ %s" % item_name
		elif items[i] is String:
			item_text = "+ %s" % items[i]
		else:
			item_text = "+ Item"

		# Stagger vertically so they don't all spawn on the same spot
		var offset_pos := base_pos + Vector2(0.0, i * -24.0)
		drop.show_drop(item_text, ThemeManager.COL_TEXT, offset_pos)


# ── Signal callbacks ────────────────────────────────────────────────────────

func _on_xp_awarded(skill_id: String, amount: int) -> void:
	show_xp_drop(skill_id, amount)


func _on_level_up(skill_id: String, new_level: int, unlocks: Array) -> void:
	show_level_up(skill_id, new_level, unlocks)


# ── Helpers ─────────────────────────────────────────────────────────────────

func _get_overlay() -> CanvasLayer:
	# Reuse a persistent CanvasLayer so feedback always renders on top.
	var overlay_name := "_FeedbackOverlay"
	if has_node(overlay_name):
		return get_node(overlay_name) as CanvasLayer

	var layer := CanvasLayer.new()
	layer.name = overlay_name
	layer.layer = 100
	add_child(layer)
	return layer
