extends CharacterBody2D

signal move_finished

@export var speed := 220.0

@onready var sprite: Sprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = $Camera2D

var target_position := Vector2.ZERO
var is_moving := false

func _ready() -> void:
	target_position = global_position
	apply_fur_color(str(GameState.profile.get("fur_color", "gold")))

func move_to(point: Vector2) -> void:
	target_position = point
	is_moving = true

func apply_fur_color(fur_color: String) -> void:
	match fur_color:
		"silver":
			sprite.self_modulate = Color(0.86, 0.88, 0.95)
		"ash":
			sprite.self_modulate = Color(0.64, 0.69, 0.75)
		_:
			sprite.self_modulate = Color(1.0, 1.0, 1.0)

func _physics_process(_delta: float) -> void:
	var delta_vector := target_position - global_position
	if delta_vector.length() <= 8.0:
		global_position = target_position
		velocity = Vector2.ZERO
		if is_moving:
			is_moving = false
			emit_signal("move_finished")
		return

	velocity = delta_vector.normalized() * speed

	# Flip sprite based on horizontal movement direction
	if delta_vector.x < 0.0:
		sprite.flip_h = true
	elif delta_vector.x > 0.0:
		sprite.flip_h = false

	move_and_slide()

func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	camera.limit_left = left
	camera.limit_top = top
	camera.limit_right = right
	camera.limit_bottom = bottom
