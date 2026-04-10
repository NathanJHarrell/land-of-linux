class_name ProgressiveReveal
extends RefCounted

## Progressive reveal system for Land of Linux.
##
## Shows fantasy names to new players and gradually reveals real Linux paths
## as they level up through growth stages. All functions are static utilities
## -- no instantiation or autoload needed.

# ── Reveal level constants ────────────────────────────────────────────────────

## Fantasy names only (tiny_pup, young_pup)
const REVEAL_FANTASY_ONLY := 0
## Fantasy primary, real secondary (brave_dog)
const REVEAL_FANTASY_PRIMARY := 1
## Real primary, fantasy secondary (wise_dog, elder_guide)
const REVEAL_REAL_PRIMARY := 2
## Real only (ascended_guide, mythic_guardian)
const REVEAL_REAL_ONLY := 3

## Maps growth stage id -> reveal level.
const _STAGE_REVEAL_MAP := {
	"tiny_pup": REVEAL_FANTASY_ONLY,
	"young_pup": REVEAL_FANTASY_ONLY,
	"brave_dog": REVEAL_FANTASY_PRIMARY,
	"wise_dog": REVEAL_REAL_PRIMARY,
	"elder_guide": REVEAL_REAL_PRIMARY,
	"ascended_guide": REVEAL_REAL_ONLY,
	"mythic_guardian": REVEAL_REAL_ONLY,
}

## Fantasy descriptions for common Linux paths, used by get_path_display().
const _PATH_FANTASY_NAMES := {
	"/home": "the home meadow",
	"/home/pup": "your home folder",
	"/etc": "the config castle",
	"/var/log": "the log swamp",
	"/var": "the variable valley",
	"/tmp": "the temporary glade",
	"/usr": "the user kingdom",
	"/usr/bin": "the tool shed",
	"/usr/local": "the local workshop",
	"/bin": "the command cave",
	"/sbin": "the guardian armory",
	"/root": "the elder's den",
	"/dev": "the device dungeon",
	"/proc": "the process pool",
	"/opt": "the optional outpost",
}

## Command fantasy names -- mirrors CommandLabel._COMMAND_FANTASY_NAMES.
const _COMMAND_FANTASY_NAMES := {
	"pwd": "Compass", "ls": "Binoculars", "cd": "Door", "find": "Tracker",
	"touch": "Seed", "mkdir": "Blueprint", "cp": "Mirror", "echo": "Voice",
	"mv": "Crate", "rm": "Eraser", "rmdir": "Demolisher", "ln": "Thread",
	"cat": "Scroll Reader", "grep": "Magnifier", "chmod": "Key Ring",
	"pushd": "Breadcrumbs", "popd": "Breadcrumbs",
	"head": "Peek Top", "tail": "Peek Bottom", "less": "Slow Reader",
	"wc": "Counter", "sort": "Organizer", "diff": "Comparer",
	"uniq": "Deduplicator", "chown": "Deed", "sudo": "Crown",
	"su": "Disguise", "pipe": "Tunnel", "redirect": "Funnel",
	"append": "Dropper", "tee": "Splitter",
	"cd_shortcuts": "Shortcuts", "pushd_popd": "Breadcrumbs",
	"ls_l": "Spyglass", "ls_a": "Ghost Goggles",
}


# ── Public API ────────────────────────────────────────────────────────────────

## Returns the current reveal level (0-3) based on the player's growth stage.
static func get_reveal_level() -> int:
	var stage: String = GameState.get_growth_stage()
	return _STAGE_REVEAL_MAP.get(stage, REVEAL_FANTASY_ONLY)


## Returns the display name for a module zone, blending fantasy and real names
## according to the player's reveal level.
##   tiny_pup / young_pup  -> "Home Folder Forest"
##   brave_dog              -> "Home Folder Forest (/home)"
##   wise_dog / elder_guide -> "/home (Home Folder Forest)"
##   ascended_guide+        -> "/home"
static func get_zone_name(module_id: String) -> String:
	var module: Dictionary = ModuleRegistry.get_module(module_id)
	if module.is_empty():
		return module_id

	var zone: Dictionary = module.get("zone", {})
	var fantasy_name: String = zone.get("fantasy_name", module.get("name", module_id))
	var real_path: String = zone.get("real_path", "")

	var level: int = get_reveal_level()
	match level:
		REVEAL_FANTASY_ONLY:
			return fantasy_name
		REVEAL_FANTASY_PRIMARY:
			if real_path.is_empty():
				return fantasy_name
			return "%s (%s)" % [fantasy_name, real_path]
		REVEAL_REAL_PRIMARY:
			if real_path.is_empty():
				return fantasy_name
			return "%s (%s)" % [real_path, fantasy_name]
		REVEAL_REAL_ONLY:
			if real_path.is_empty():
				return fantasy_name
			return real_path
		_:
			return fantasy_name


## Returns the display name for a command, blending fantasy and real names
## according to the player's reveal level.
##   tiny_pup               -> "Compass"
##   young_pup / brave_dog  -> "Compass (pwd)"
##   wise_dog+              -> "pwd (Compass)"
static func get_command_name(command_id: String) -> String:
	var fantasy_name: String = _COMMAND_FANTASY_NAMES.get(command_id, "")
	var has_fantasy: bool = not fantasy_name.is_empty()

	var level: int = get_reveal_level()
	match level:
		REVEAL_FANTASY_ONLY:
			if has_fantasy:
				return fantasy_name
			return command_id
		REVEAL_FANTASY_PRIMARY:
			if has_fantasy:
				return "%s (%s)" % [fantasy_name, command_id]
			return command_id
		REVEAL_REAL_PRIMARY:
			if has_fantasy:
				return "%s (%s)" % [command_id, fantasy_name]
			return command_id
		REVEAL_REAL_ONLY:
			return command_id
		_:
			if has_fantasy:
				return fantasy_name
			return command_id


## Returns a display string for a real filesystem path, blending a fantasy
## description according to the player's reveal level.
##   tiny_pup / young_pup  -> "your home folder"  (for /home/pup)
##   brave_dog              -> "/home/pup (your home folder)"
##   wise_dog+              -> "/home/pup"
static func get_path_display(real_path: String) -> String:
	var fantasy_desc: String = _lookup_path_fantasy(real_path)
	var has_fantasy: bool = not fantasy_desc.is_empty()

	var level: int = get_reveal_level()
	match level:
		REVEAL_FANTASY_ONLY:
			if has_fantasy:
				return fantasy_desc
			return real_path
		REVEAL_FANTASY_PRIMARY:
			if has_fantasy:
				return "%s (%s)" % [real_path, fantasy_desc]
			return real_path
		REVEAL_REAL_PRIMARY, REVEAL_REAL_ONLY:
			return real_path
		_:
			if has_fantasy:
				return fantasy_desc
			return real_path


# ── Private helpers ───────────────────────────────────────────────────────────

## Looks up a fantasy description for the given real path.
## Tries an exact match first, then walks up parent directories to find the
## closest matching ancestor (e.g. /home/pup/Documents -> "your home folder"
## from /home/pup).
static func _lookup_path_fantasy(real_path: String) -> String:
	# Exact match
	if _PATH_FANTASY_NAMES.has(real_path):
		return _PATH_FANTASY_NAMES[real_path]

	# Walk up the path to find closest ancestor match
	var current: String = real_path
	while current != "/" and not current.is_empty():
		var slash_pos: int = current.rfind("/")
		if slash_pos <= 0:
			current = "/"
		else:
			current = current.substr(0, slash_pos)
		if _PATH_FANTASY_NAMES.has(current):
			# Build a relative description: "deep in the log swamp"
			var base_fantasy: String = _PATH_FANTASY_NAMES[current]
			var remainder: String = real_path.substr(current.length())
			if remainder.is_empty():
				return base_fantasy
			return "deep in %s" % base_fantasy

	return ""
