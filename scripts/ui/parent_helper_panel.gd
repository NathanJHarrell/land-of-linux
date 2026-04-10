extends PanelContainer

@onready var title_label: Label = $Margin/VBox/TitleLabel
@onready var path_label: Label = $Margin/VBox/PathLabel
@onready var unlocked_label: Label = $Margin/VBox/UnlockedLabel
@onready var tips_label: Label = $Margin/VBox/TipsLabel

func configure(current_path: String, unlocked_commands: Array, tips: Array) -> void:
	var command_labels: Array[String] = []
	for command_id in unlocked_commands:
		command_labels.append(str(command_id))

	var tip_lines: Array[String] = []
	for tip in tips:
		tip_lines.append(str(tip))

	title_label.text = "Parent Helper"
	path_label.text = "Current path: %s" % current_path
	unlocked_label.text = "Unlocked commands: %s" % ", ".join(command_labels)
	tips_label.text = "Tips:\n- %s" % "\n- ".join(tip_lines)
