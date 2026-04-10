extends Control

signal completed(context_id: String)

const PORTRAIT_PATHS := {
	"Narrator": "res://assets/world/puppy.svg",
	"Wise Old Bob": "res://assets/world/wise_old_bob.svg",
	"Old Tanglestack": "res://assets/world/old_tanglestack.svg",
	"Letter Mouse": "res://assets/world/letter_mouse.svg",
	"Picture Bird": "res://assets/world/picture_bird.svg",
	"Song Cricket": "res://assets/world/song_cricket.svg",
	"Elder Owl": "res://assets/world/elder_owl.svg",
	"Hootsworth": "res://assets/world/hootsworth.svg",
	"Taskmaster Chip": "res://assets/world/taskmaster_chip.svg",
	"Clover": "res://assets/world/clover.svg",
	"Ember": "res://assets/world/ember.svg",
	"Fern": "res://assets/world/fern.svg",
	"Flicker": "res://assets/world/flicker.svg",
	"Grayson": "res://assets/world/grayson.svg",
	"Nutkin": "res://assets/world/nutkin.svg",
	"Prickle": "res://assets/world/prickle.svg",
	"Ribbert": "res://assets/world/ribbert.svg",
	"Rusty": "res://assets/world/rusty.svg",
	"Sheldon": "res://assets/world/sheldon.svg",
	"Slinky": "res://assets/world/slinky.svg",
	"Bandit": "res://assets/world/bandit.svg",
	"Lily the Librarian": "res://assets/world/lily_librarian.svg",
	"Bog Warden": "res://assets/world/bog_warden.svg",
	"Murk Log Keeper": "res://assets/world/murk_log_keeper.svg",
	"Swamp Sage": "res://assets/world/swamp_sage.svg",
	"Castle Steward": "res://assets/world/castle_steward.svg",
	"Stone Gargoyle King": "res://assets/world/stone_gargoyle.svg",
	"Gate Guardian": "res://assets/world/gate_guardian.svg",
	"Key Keeper": "res://assets/world/key_keeper.svg",
	"Shadow Knight": "res://assets/world/shadow_knight.svg",
	"Scroll Golem": "res://assets/world/scroll_golem.svg",
	"Pipe Master": "res://assets/world/pipe_master.svg",
	"Pipe Sprite": "res://assets/world/pipe_sprite.svg",
}
var _portrait_cache := {}

var lines: Array = []
var current_index := 0
var context_id := ""
var title_text := "Story"
var _closing := false

@onready var speaker_label: Label = $Dimmer/Panel/HBox/VBox/TopRow/SpeakerLabel
@onready var body_label: RichTextLabel = $Dimmer/Panel/HBox/VBox/BodyLabel
@onready var progress_label: Label = $Dimmer/Panel/HBox/VBox/TopRow/ProgressLabel
@onready var next_button: Button = $Dimmer/Panel/HBox/VBox/ButtonRow/NextButton
@onready var portrait: TextureRect = $Dimmer/Panel/HBox/PortraitMargin/Portrait

func configure(options: Dictionary) -> void:
	lines = options.get("lines", [])
	context_id = str(options.get("context_id", ""))
	title_text = str(options.get("title", "Story"))
	current_index = 0
	if is_node_ready():
		_render_line()

func _ready() -> void:
	next_button.pressed.connect(_on_next_button_pressed)
	$Dimmer/Panel/HBox/VBox/ButtonRow/CloseButton.pressed.connect(_on_close_button_pressed)
	_render_line()
	ModalAnimator.animate_open($Dimmer, $Dimmer/Panel)

func _render_line() -> void:
	if lines.is_empty():
		speaker_label.text = "Narrator"
		body_label.text = _format_body("The story panel is waiting for its first lines.")
		progress_label.text = "0/0"
		next_button.text = "Done"
		_set_portrait("Narrator")
		return

	var line: Dictionary = lines[min(current_index, lines.size() - 1)]
	var speaker := str(line.get("speaker", "Narrator"))
	speaker_label.text = speaker
	body_label.text = _format_body(str(line.get("text", "")))
	progress_label.text = "%d/%d" % [current_index + 1, lines.size()]
	next_button.text = "Done" if current_index >= lines.size() - 1 else "Next"
	_set_portrait(speaker)

func _set_portrait(speaker: String) -> void:
	var tex: Texture2D = _load_portrait(speaker)
	if tex:
		portrait.texture = tex
		portrait.visible = true
	else:
		portrait.texture = _load_portrait("Narrator")
		portrait.visible = true

func _load_portrait(speaker: String) -> Texture2D:
	if _portrait_cache.has(speaker):
		return _portrait_cache[speaker]
	var path: String = PORTRAIT_PATHS.get(speaker, "")
	if path.is_empty():
		return null
	var tex: Texture2D = load(path)
	_portrait_cache[speaker] = tex
	return tex

func _format_body(raw: String) -> String:
	return raw.replace("[cmd]", "[b][color=#5ce65c]").replace("[/cmd]", "[/color][/b]")

func _on_next_button_pressed() -> void:
	if lines.is_empty() or current_index >= lines.size() - 1:
		if _closing:
			return
		_closing = true
		ModalAnimator.animate_close($Dimmer, $Dimmer/Panel, func():
			emit_signal("completed", context_id)
			queue_free()
		)
		return

	current_index += 1
	_render_line()

func _on_close_button_pressed() -> void:
	if _closing:
		return
	_closing = true
	ModalAnimator.animate_close($Dimmer, $Dimmer/Panel, func():
		emit_signal("completed", context_id)
		queue_free()
	)
