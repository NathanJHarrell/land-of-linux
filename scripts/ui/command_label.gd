class_name CommandLabel
extends RefCounted
## Utility class for converting [cmd]...[/cmd] tags into styled BBCode
## that RichTextLabel can render as colored command pills.
##
## Usage:
##   var styled = CommandLabel.process_command_tags("Use [cmd]ls[/cmd] to look around.")
##   rich_text_label.bbcode_text = styled
##
## The output uses Godot 4 BBCode tags: [font], [color], [bgcolor], and the
## custom [cmd] effect tag (see CommandBBCodeEffect). The [cmd] tag handles
## per-character coloring, while the surrounding tags provide the pill
## background, padding, and monospace font.

const MONO_FONT_PATH := "res://assets/fonts/mono.ttf"

## Skill color definitions (mirrored from ThemeManager for static access)
const _SKILL_COLORS := {
	"pathfinding": Color(0.29, 0.56, 0.85),
	"scouting": Color(0.85, 0.68, 0.24),
	"construction": Color(0.33, 0.69, 0.38),
	"crafting": Color(0.90, 0.58, 0.24),
	"reading": Color(0.60, 0.36, 0.71),
	"investigation": Color(0.24, 0.71, 0.66),
	"permissions": Color(0.82, 0.28, 0.28),
	"plumbing": Color(0.68, 0.71, 0.74),
}

const _COMMAND_SKILLS := {
	"pwd": "pathfinding", "cd": "pathfinding", "pushd": "pathfinding", "popd": "pathfinding",
	"ls": "scouting", "find": "scouting",
	"touch": "construction", "mkdir": "construction", "cp": "construction", "echo": "construction",
	"mv": "crafting", "rm": "crafting", "rmdir": "crafting", "ln": "crafting",
	"cat": "reading", "head": "reading", "tail": "reading", "less": "reading", "wc": "reading",
	"grep": "investigation", "sort": "investigation", "diff": "investigation", "uniq": "investigation",
	"chmod": "permissions", "chown": "permissions", "sudo": "permissions", "su": "permissions",
	"pipe": "plumbing", "redirect": "plumbing", "append": "plumbing", "tee": "plumbing",
}

const _COMMAND_FANTASY_NAMES := {
	"pwd": "Compass", "ls": "Binoculars", "cd": "Door", "find": "Tracker",
	"touch": "Seed", "mkdir": "Blueprint", "cp": "Mirror", "echo": "Voice",
	"mv": "Crate", "rm": "Eraser", "rmdir": "Demolisher", "ln": "Thread",
	"cat": "Scroll Reader", "grep": "Magnifier", "chmod": "Key Ring",
	"pushd": "Breadcrumbs", "popd": "Breadcrumbs",
	"head": "Peek Top", "tail": "Peek Bottom", "less": "Slow Reader", "wc": "Counter",
	"sort": "Organizer", "diff": "Comparer", "uniq": "Deduplicator",
	"chown": "Deed", "sudo": "Crown", "su": "Disguise",
}

## Skill display names for tooltips
const _SKILL_DISPLAY_NAMES := {
	"pathfinding": "Pathfinding",
	"scouting": "Scouting",
	"construction": "Construction",
	"crafting": "Crafting",
	"reading": "Reading",
	"investigation": "Investigation",
	"permissions": "Permissions",
	"plumbing": "Plumbing",
}

## Short descriptions for tooltip display
const _COMMAND_DESCRIPTIONS := {
	"pwd": "See where you are",
	"ls": "See what's around you",
	"cd": "Move to a new place",
	"find": "Track something down",
	"touch": "Plant a new file",
	"mkdir": "Build a new folder",
	"cp": "Copy something",
	"echo": "Say something out loud",
	"mv": "Move or rename something",
	"rm": "Erase a file",
	"rmdir": "Tear down an empty folder",
	"ln": "Link two things together",
	"cat": "Read a whole scroll",
	"head": "Peek at the top of a file",
	"tail": "Peek at the bottom of a file",
	"less": "Read a file slowly, page by page",
	"wc": "Count words and lines",
	"grep": "Search inside files",
	"sort": "Put things in order",
	"diff": "Compare two things",
	"uniq": "Remove duplicates",
	"chmod": "Change who can access something",
	"chown": "Change who owns something",
	"sudo": "Use elevated power",
	"su": "Become someone else",
	"pushd": "Drop breadcrumbs and move",
	"popd": "Follow breadcrumbs back",
	"pipe": "Chain commands together",
	"redirect": "Send output to a file",
	"append": "Add output to the end of a file",
	"tee": "Send output to a file and the screen",
}


## Replaces all [cmd]...[/cmd] tags in the input text with styled BBCode
## that renders as a colored pill with monospace font.
##
## The text inside the tag is treated as the command name (e.g., "ls", "cd Documents").
## The base command (first word) is used for color and skill lookup.
##
## Example:
##   Input:  "Use [cmd]ls[/cmd] to look around."
##   Output: "[font=res://assets/fonts/mono.ttf][bgcolor=#D9AD3D20][cmd cmd=ls] ls [/cmd][/bgcolor][/font]"
static func process_command_tags(text: String) -> String:
	var result := ""
	var search_pos := 0

	while search_pos < text.length():
		var open_start := text.find("[cmd]", search_pos)
		if open_start == -1:
			# No more tags, append the rest
			result += text.substr(search_pos)
			break

		# Append text before the tag
		result += text.substr(search_pos, open_start - search_pos)

		var content_start := open_start + 5  # len("[cmd]")
		var close_start := text.find("[/cmd]", content_start)
		if close_start == -1:
			# Malformed tag, append the rest as-is
			result += text.substr(open_start)
			break

		var content := text.substr(content_start, close_start - content_start)
		var base_command := _extract_base_command(content)
		var color := _get_color_for_command(base_command)
		# Background is the skill color at ~12% opacity for a subtle pill
		var bg_hex := color.to_html(false) + "20"

		# Build the styled BBCode pill
		# Uses spaces around the content for padding within the pill
		result += "[font=%s][bgcolor=#%s][cmd cmd=%s] %s [/cmd][/bgcolor][/font]" % [
			MONO_FONT_PATH, bg_hex, base_command, content
		]

		search_pos = close_start + 6  # len("[/cmd]")

	return result


## Returns a tooltip string for a command, showing its fantasy name, skill, and description.
##
## Example:
##   get_tooltip_for_command("ls")
##   -> "ls (Binoculars) - Scouting\nSee what's around you"
static func get_tooltip_for_command(command: String) -> String:
	var base_cmd := _extract_base_command(command)

	var fantasy_name: String = _COMMAND_FANTASY_NAMES.get(base_cmd, base_cmd)
	var skill_id: String = _COMMAND_SKILLS.get(base_cmd, "")
	var skill_name: String = _SKILL_DISPLAY_NAMES.get(skill_id, "Unknown")
	var description: String = _COMMAND_DESCRIPTIONS.get(base_cmd, "")

	var tooltip := "%s (%s) - %s" % [base_cmd, fantasy_name, skill_name]
	if description != "":
		tooltip += "\n%s" % description
	return tooltip


## Extracts the base command from a string that might include arguments.
## e.g., "ls -la" -> "ls", "cd Documents" -> "cd"
static func _extract_base_command(text: String) -> String:
	var trimmed := text.strip_edges()
	var space_pos := trimmed.find(" ")
	if space_pos != -1:
		return trimmed.substr(0, space_pos)
	return trimmed


## Looks up the skill color for a command. Falls back to a default blue.
static func _get_color_for_command(command: String) -> Color:
	var skill_id: String = _COMMAND_SKILLS.get(command, "")
	if skill_id != "" and _SKILL_COLORS.has(skill_id):
		return _SKILL_COLORS[skill_id]
	return Color(0.29, 0.56, 0.85)
