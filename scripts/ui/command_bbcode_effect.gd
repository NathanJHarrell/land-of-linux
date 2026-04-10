@tool
class_name CommandBBCodeEffect
extends RichTextEffect
## Custom RichTextEffect that colors characters inside [cmd]...[/cmd] tags
## based on the command's skill color from ThemeManager.
##
## Usage: Add this effect to a RichTextLabel's custom_effects array,
## then use [cmd]ls[/cmd] in BBCode text.
##
## Note: RichTextEffect operates per-character. For full pill styling
## (background, monospace font), use CommandLabel.process_command_tags()
## to preprocess text before assigning it to a RichTextLabel.

var bbcode := "cmd"


func _process_custom_fx(char_fx: CharFXTransform) -> bool:
	# Extract the command text from the environment if available,
	# otherwise we cannot look up the color.
	# In Godot 4, the env dictionary is populated from bbcode options:
	#   [cmd cmd=ls]ls[/cmd] -> env["cmd"] = "ls"
	# CommandLabel.process_command_tags() inserts this automatically.

	var command: String = ""
	if char_fx.env.has("cmd"):
		command = str(char_fx.env["cmd"])

	if command != "":
		var color := _get_color_for_command(command)
		char_fx.color = color
	else:
		# Fallback: use a generic monospace-style tint
		char_fx.color = Color(0.29, 0.56, 0.85)

	return true


func _get_color_for_command(command: String) -> Color:
	# Try to use ThemeManager autoload if available at runtime
	if not Engine.is_editor_hint():
		var theme_manager = Engine.get_main_loop()
		if theme_manager and theme_manager.has_method("get_tree"):
			var tree = theme_manager as SceneTree
			if tree and tree.root.has_node("ThemeManager"):
				var tm = tree.root.get_node("ThemeManager")
				if tm.has_method("get_command_color"):
					return tm.get_command_color(command)

	# Fallback: inline skill color lookup for editor preview / standalone use
	var skills := {
		"pwd": "pathfinding", "cd": "pathfinding", "pushd": "pathfinding", "popd": "pathfinding",
		"ls": "scouting", "find": "scouting",
		"touch": "construction", "mkdir": "construction", "cp": "construction", "echo": "construction",
		"mv": "crafting", "rm": "crafting", "rmdir": "crafting", "ln": "crafting",
		"cat": "reading", "head": "reading", "tail": "reading", "less": "reading", "wc": "reading",
		"grep": "investigation", "sort": "investigation", "diff": "investigation", "uniq": "investigation",
		"chmod": "permissions", "chown": "permissions", "sudo": "permissions", "su": "permissions",
		"pipe": "plumbing", "redirect": "plumbing", "append": "plumbing", "tee": "plumbing",
	}
	var colors := {
		"pathfinding": Color(0.29, 0.56, 0.85),
		"scouting": Color(0.85, 0.68, 0.24),
		"construction": Color(0.33, 0.69, 0.38),
		"crafting": Color(0.90, 0.58, 0.24),
		"reading": Color(0.60, 0.36, 0.71),
		"investigation": Color(0.24, 0.71, 0.66),
		"permissions": Color(0.82, 0.28, 0.28),
		"plumbing": Color(0.68, 0.71, 0.74),
	}

	if skills.has(command) and colors.has(skills[command]):
		return colors[skills[command]]
	return Color(0.29, 0.56, 0.85)
