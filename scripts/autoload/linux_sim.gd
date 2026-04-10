extends Node

const MODULE_ID := "core_v1"

func ensure_profile_filesystem() -> void:
	var filesystem := GameState.get_filesystem()
	if filesystem.is_empty():
		GameState.set_filesystem(build_default_tree(GameState.profile.get("linux_username", "pup")))

func build_default_tree(username: String) -> Dictionary:
	var world_data: Dictionary = ModuleRegistry.get_content(MODULE_ID, "world")
	var tree := _make_dir("/")
	var home_path := "/home/%s" % username

	_ensure_dir(tree, "/home")
	_ensure_dir(tree, home_path)

	var system_dirs: Array = world_data.get("system_directories", ["var", "opt", "tmp", "etc"])
	for dir_name in system_dirs:
		_ensure_dir(tree, "/%s" % str(dir_name))

	for dir_name in world_data.get("starter_directories", []):
		_ensure_dir(tree, "%s/%s" % [home_path, str(dir_name)])

	for file_def in world_data.get("starter_files", []):
		var raw_path := str(file_def.get("path", ""))
		if raw_path.is_empty():
			continue
		_add_file(tree, format_path(raw_path, username), file_def)

	return tree

func build_event_sandbox(event_data: Dictionary) -> Dictionary:
	var username := str(GameState.profile.get("linux_username", "pup"))
	var tree := build_default_tree(username)
	var spawn_path := format_path(str(event_data.get("spawn_path", "/home/<user>/Downloads")), username)
	var creature_file := str(event_data.get("creature_file", "creature.dat"))
	_add_file(tree, "%s/%s" % [spawn_path, creature_file], {
		"type": "file",
		"kind": str(event_data.get("kind", "generic")),
		"display_name": str(event_data.get("name", "Creature"))
	})
	return tree

func build_tanglestack_sandbox() -> Dictionary:
	var world_data: Dictionary = ModuleRegistry.get_content(MODULE_ID, "world")
	var boss_data: Dictionary = world_data.get("boss_preview", {})
	var username := str(GameState.profile.get("linux_username", "pup"))
	var tree := build_default_tree(username)
	var source_path := format_path(str(boss_data.get("source_path", "/home/<user>/TanglestackLair/OldTanglestack")), username)
	_ensure_dir(tree, source_path)
	_add_file(tree, "%s/clutter.log" % source_path, {
		"type": "file",
		"kind": "text",
		"display_name": "clutter.log"
	})
	return tree

func format_path(path_template: String, username: String = "") -> String:
	var resolved_username := username
	if resolved_username.is_empty():
		resolved_username = str(GameState.profile.get("linux_username", "pup"))
	return path_template.replace("<user>", resolved_username)

func execute(command_text: String, context: Dictionary = {}) -> Dictionary:
	ensure_profile_filesystem()

	var normalized := command_text.strip_edges()
	if normalized.is_empty():
		return {
			"ok": false,
			"output": "Wise Old Bob: Try a command you already know.",
			"command": "",
			"args": [],
			"cwd": _extract_cwd(context)
		}

	var tokens := normalized.split(" ", false)
	var command_name := str(tokens[0]).to_lower()
	var args: Array = []
	if tokens.size() > 1:
		args = tokens.slice(1, tokens.size())

	var allowed_commands: Array = context.get("allowed_commands", [])
	if not allowed_commands.is_empty() and not allowed_commands.has(command_name):
		return {
			"ok": false,
			"output": "Wise Old Bob: That command is not available here yet.",
			"command": command_name,
			"args": args,
			"cwd": _extract_cwd(context)
		}

	if not GameState.has_command(command_name):
		return {
			"ok": false,
			"output": "Wise Old Bob: That command is still locked.",
			"command": command_name,
			"args": args,
			"cwd": _extract_cwd(context)
		}

	var using_sandbox := context.has("filesystem")
	var persist_state := bool(context.get("persist_state", not using_sandbox))
	var tree: Dictionary = context.get("filesystem", {})
	if using_sandbox:
		tree = tree.duplicate(true)
	else:
		tree = GameState.get_filesystem()

	var cwd := _extract_cwd(context)
	var result := {
		"ok": false,
		"output": "Wise Old Bob: That command is not part of this lesson yet.",
		"command": command_name,
		"args": args,
		"cwd": cwd,
		"filesystem": tree
	}

	match command_name:
		"pwd":
			result = _run_pwd(cwd)
		"ls":
			result = _run_ls(tree, cwd, args)
		"cd":
			result = _run_cd(tree, cwd, args)
		"mv":
			result = _run_mv(tree, cwd, args)
		"touch":
			result = _run_touch(tree, cwd, args)
		"mkdir":
			result = _run_mkdir(tree, cwd, args)
		"cp":
			result = _run_cp(tree, cwd, args)
		"rm":
			result = _run_rm(tree, cwd, args)
		"cat":
			result = _run_cat(tree, cwd, args)
		"head":
			result = _run_head(tree, cwd, args)
		"tail":
			result = _run_tail(tree, cwd, args)
		"less":
			result = _run_less(tree, cwd, args)
		"wc":
			result = _run_wc(tree, cwd, args)
		"grep":
			result = _run_grep(tree, cwd, args)
		"sort":
			result = _run_sort(tree, cwd, args)
		"diff":
			result = _run_diff(tree, cwd, args)
		"uniq":
			result = _run_uniq(tree, cwd, args)
		"chmod":
			result = _run_chmod(tree, cwd, args)
		"chown":
			result = _run_chown(tree, cwd, args)
		"sudo":
			result = _run_sudo(tree, cwd, args, context)
		"su":
			result = _run_su(cwd, args)
		"pipe":
			result = _run_pipe(tree, cwd, args)
		"redirect":
			result = _run_redirect(tree, cwd, args)
		"append":
			result = _run_append(tree, cwd, args)
		"tee":
			result = _run_tee(tree, cwd, args)

	result["command"] = command_name
	result["args"] = args
	result["filesystem"] = tree

	if result.get("ok", false):
		if using_sandbox:
			context["filesystem"] = tree
		elif persist_state:
			GameState.set_filesystem(tree, false)
			GameState.set_current_directory(str(result.get("cwd", cwd)), false)
			GameState.save()
			GameState.emit_signal("profile_changed")

	return result

func get_directory_suggestions(cwd: String, tree: Dictionary = {}, options: Dictionary = {}) -> Array[Dictionary]:
	var active_tree := tree
	if active_tree.is_empty():
		ensure_profile_filesystem()
		active_tree = GameState.get_filesystem()

	var suggestions: Array[Dictionary] = []
	var node := _get_node(active_tree, cwd)
	if node.is_empty():
		return suggestions

	var show_full_paths := bool(options.get("full_paths", false))
	var objective_path := str(options.get("objective_path", ""))
	var parent_path := _parent_path(cwd)
	suggestions.append({
		"label": ".. -> %s" % parent_path if show_full_paths else "..",
		"command": "cd ..",
		"path": parent_path
	})

	var children: Dictionary = node.get("children", {})
	var names := children.keys()
	names.sort()
	for child_name in names:
		var child: Dictionary = children[child_name]
		if str(child.get("type", "")) == "dir":
			var child_path := _join_path(cwd, str(child_name))
			var label := str(child_name)
			if show_full_paths:
				label = "%s -> %s" % [label, child_path]
			if not objective_path.is_empty() and child_path == objective_path:
				label += "  (Goal)"
			suggestions.append({
				"label": label,
				"command": "cd %s" % str(child_name),
				"path": child_path
			})
	return suggestions

func describe_directory_entries(cwd: String, tree: Dictionary = {}) -> Array[Dictionary]:
	var active_tree := tree
	if active_tree.is_empty():
		ensure_profile_filesystem()
		active_tree = GameState.get_filesystem()
	var node := _get_node(active_tree, cwd)
	if node.is_empty():
		return []

	var children: Dictionary = node.get("children", {})
	if children.is_empty():
		return []

	var names := children.keys()
	names.sort()
	var entries: Array[Dictionary] = []
	for child_name in names:
		var child: Dictionary = children[child_name]
		entries.append({
			"name": str(child_name),
			"type": str(child.get("type", "file")),
			"kind": str(child.get("kind", "generic")),
			"path": _join_path(cwd, str(child_name))
		})
	return entries

func describe_directory(cwd: String, tree: Dictionary = {}, options: Dictionary = {}) -> String:
	var entries := describe_directory_entries(cwd, tree)
	if entries.is_empty():
		var active_tree := tree
		if active_tree.is_empty():
			ensure_profile_filesystem()
			active_tree = GameState.get_filesystem()
		if _get_node(active_tree, cwd).is_empty():
			return "This path is empty."
		return "Nothing is here yet."

	var raw_labels: Array[String] = []
	for entry in entries:
		if str(entry.get("type", "")) == "dir":
			raw_labels.append("%s/" % str(entry.get("name", "")))
		else:
			raw_labels.append(str(entry.get("name", "")))

	if not bool(options.get("pretty_output", false)):
		return " ".join(raw_labels)

	var show_full_paths := bool(options.get("full_paths", false))
	var objective_path := str(options.get("objective_path", ""))
	var helper_lines: Array[String] = []
	for entry in entries:
		var line := "%s %s" % [_helper_entry_tag(entry), str(entry.get("name", ""))]
		if show_full_paths:
			line += " -> %s" % str(entry.get("path", ""))
		if not objective_path.is_empty() and str(entry.get("path", "")) == objective_path:
			line += "  (Goal)"
		helper_lines.append(line)

	return "%s\nHelper view:\n%s" % [" ".join(raw_labels), "\n".join(helper_lines)]

# ---------------------------------------------------------------------------
# Phase 1 Commands
# ---------------------------------------------------------------------------

func _run_pwd(cwd: String) -> Dictionary:
	return {
		"ok": true,
		"output": cwd,
		"cwd": cwd
	}

func _run_ls(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	# Parse flags and path argument separately.
	# Accepted flags: -a (show hidden), -l (detailed view), -la / -al (both).
	# NOTE: -l flag support (detailed/long view) is a future enhancement.
	var flags: Array[String] = []
	var path_arg := ""
	for arg in args:
		var a := str(arg)
		if a.begins_with("-"):
			flags.append(a)
		elif path_arg.is_empty():
			path_arg = a

	var _show_hidden := false
	for flag in flags:
		if flag in ["-a", "-la", "-al"]:
			_show_hidden = true

	var target_path := cwd
	if not path_arg.is_empty():
		target_path = _resolve_path(cwd, path_arg)

	var node := _get_node(tree, target_path)
	if node.is_empty():
		return _error("ls: cannot access '%s': No such file or directory" % target_path, cwd)
	if str(node.get("type", "")) != "dir":
		return _error("ls: %s is not a directory" % target_path, cwd)

	# Currently all children are shown regardless of -a flag since the virtual
	# filesystem does not yet distinguish hidden files from visible ones.
	# When hidden file support is added, filter children here based on
	# _show_hidden. For now, -a is accepted without error.
	return {
		"ok": true,
		"output": describe_directory(target_path, tree),
		"cwd": cwd,
		"entries": node.get("children", {}).keys(),
		"target_path": target_path
	}

func _run_cd(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	var username := str(GameState.profile.get("linux_username", "pup"))
	var target_path := "/home/%s" % username
	if not args.is_empty():
		target_path = _resolve_path(cwd, str(args[0]))

	var node := _get_node(tree, target_path)
	if node.is_empty():
		return _error("cd: no such file or directory: %s" % str(args[0] if not args.is_empty() else target_path), cwd)
	if str(node.get("type", "")) != "dir":
		return _error("cd: not a directory: %s" % target_path, cwd)

	return {
		"ok": true,
		"output": "Changed directory to %s" % target_path,
		"cwd": target_path
	}

func _run_mv(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("mv: missing destination file operand", cwd)

	var source_path := _resolve_path(cwd, str(args[0]))
	var destination_path := _resolve_path(cwd, str(args[1]))
	var move_result := _move_node(tree, source_path, destination_path)
	if not move_result.get("ok", false):
		return _error(str(move_result.get("error", "mv: failed")), cwd)

	return {
		"ok": true,
		"output": "Moved %s to %s" % [move_result.get("name", ""), move_result.get("final_path", "")],
		"cwd": cwd,
		"moved": move_result
	}

func _run_touch(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("touch: missing file operand", cwd)

	var file_path := _resolve_path(cwd, str(args[0]))
	var parent_path := _parent_path(file_path)
	var file_name := _basename(file_path)

	var parent_node := _get_node(tree, parent_path)
	if parent_node.is_empty() or str(parent_node.get("type", "")) != "dir":
		return _error("touch: cannot touch '%s': No such file or directory" % str(args[0]), cwd)

	var children: Dictionary = parent_node.get("children", {})
	# If file already exists, silently succeed (like real touch).
	if not children.has(file_name):
		children[file_name] = {
			"name": file_name,
			"type": "file",
			"kind": "generic",
			"display_name": file_name
		}
		parent_node["children"] = children

	return {
		"ok": true,
		"output": "Created %s" % file_name,
		"cwd": cwd
	}

func _run_mkdir(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("mkdir: missing operand", cwd)

	var dir_path := _resolve_path(cwd, str(args[0]))
	var parent_path := _parent_path(dir_path)
	var dir_name := _basename(dir_path)

	var parent_node := _get_node(tree, parent_path)
	if parent_node.is_empty() or str(parent_node.get("type", "")) != "dir":
		return _error("mkdir: cannot create directory '%s': No such file or directory" % str(args[0]), cwd)

	var children: Dictionary = parent_node.get("children", {})
	if children.has(dir_name):
		return _error("mkdir: cannot create directory '%s': File exists" % str(args[0]), cwd)

	children[dir_name] = _make_dir(dir_name)
	parent_node["children"] = children

	return {
		"ok": true,
		"output": "Created directory %s" % dir_name,
		"cwd": cwd
	}

func _run_cp(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("cp: missing destination file operand", cwd)

	var source_path := _resolve_path(cwd, str(args[0]))
	var destination_path := _resolve_path(cwd, str(args[1]))

	var source_node := _get_node(tree, source_path)
	if source_node.is_empty():
		return _error("cp: cannot stat '%s': No such file or directory" % str(args[0]), cwd)

	var source_name := _basename(source_path)
	var dest_node := _get_node(tree, destination_path)

	var final_parent_path := ""
	var final_name := ""

	if not dest_node.is_empty() and str(dest_node.get("type", "")) == "dir":
		# Destination is an existing directory — copy into it with same name.
		final_parent_path = destination_path
		final_name = source_name
	else:
		# Destination is a file path — copy with new name.
		final_parent_path = _parent_path(destination_path)
		final_name = _basename(destination_path)

	var final_parent := _get_node(tree, final_parent_path)
	if final_parent.is_empty() or str(final_parent.get("type", "")) != "dir":
		return _error("cp: cannot create '%s': No such file or directory" % str(args[1]), cwd)

	# Deep-copy the source node.
	var copied_node: Dictionary = source_node.duplicate(true)
	copied_node["name"] = final_name

	var parent_children: Dictionary = final_parent.get("children", {})
	parent_children[final_name] = copied_node
	final_parent["children"] = parent_children

	var final_path := _join_path(final_parent_path, final_name)
	return {
		"ok": true,
		"output": "Copied %s to %s" % [source_name, final_path],
		"cwd": cwd
	}

func _run_rm(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("rm: missing operand", cwd)

	var file_path := _resolve_path(cwd, str(args[0]))
	var node := _get_node(tree, file_path)
	if node.is_empty():
		return _error("rm: cannot remove '%s': No such file or directory" % str(args[0]), cwd)

	if str(node.get("type", "")) == "dir":
		return _error("rm: cannot remove '%s': Is a directory" % str(args[0]), cwd)

	var parent_path := _parent_path(file_path)
	var file_name := _basename(file_path)
	var parent_node := _get_node(tree, parent_path)
	var children: Dictionary = parent_node.get("children", {})
	children.erase(file_name)
	parent_node["children"] = children

	return {
		"ok": true,
		"output": "Removed %s" % file_name,
		"cwd": cwd
	}

# ---------------------------------------------------------------------------
# Phase 2 Commands — Reading
# ---------------------------------------------------------------------------

func _run_cat(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("cat: missing operand", cwd)

	var file_path := _resolve_path(cwd, str(args[0]))
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	return {
		"ok": true,
		"output": str(result.get("content", "")),
		"cwd": cwd
	}

func _run_head(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	var line_count := 10
	var file_arg := ""

	# Parse -n N flag and file argument.
	var i := 0
	while i < args.size():
		var a := str(args[i])
		if a == "-n" and i + 1 < args.size():
			line_count = int(str(args[i + 1]))
			if line_count <= 0:
				line_count = 10
			i += 2
		elif file_arg.is_empty() and not a.begins_with("-"):
			file_arg = a
			i += 1
		else:
			i += 1

	if file_arg.is_empty():
		return _error("head: missing operand", cwd)

	var file_path := _resolve_path(cwd, file_arg)
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	var lines := content.split("\n")
	var taken := lines.slice(0, mini(line_count, lines.size()))

	return {
		"ok": true,
		"output": "\n".join(taken),
		"cwd": cwd
	}

func _run_tail(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	var line_count := 10
	var file_arg := ""

	# Parse -n N flag and file argument.
	var i := 0
	while i < args.size():
		var a := str(args[i])
		if a == "-n" and i + 1 < args.size():
			line_count = int(str(args[i + 1]))
			if line_count <= 0:
				line_count = 10
			i += 2
		elif file_arg.is_empty() and not a.begins_with("-"):
			file_arg = a
			i += 1
		else:
			i += 1

	if file_arg.is_empty():
		return _error("tail: missing operand", cwd)

	var file_path := _resolve_path(cwd, file_arg)
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	var lines := content.split("\n")
	var start_index := maxi(0, lines.size() - line_count)
	var taken := lines.slice(start_index, lines.size())

	return {
		"ok": true,
		"output": "\n".join(taken),
		"cwd": cwd
	}

func _run_less(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("less: missing operand", cwd)

	var file_path := _resolve_path(cwd, str(args[0]))
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	return {
		"ok": true,
		"output": content + "\n(End of file - press q to quit)",
		"cwd": cwd
	}

func _run_wc(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("wc: missing operand", cwd)

	var file_arg := str(args[0])
	var file_path := _resolve_path(cwd, file_arg)
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	var lines := content.split("\n")
	var line_count := lines.size()
	var word_count := 0
	for line in lines:
		var words := str(line).split(" ", false)
		word_count += words.size()
	var char_count := content.length()

	var file_name := _basename(file_path)
	return {
		"ok": true,
		"output": "  %d  %d  %d %s" % [line_count, word_count, char_count, file_name],
		"cwd": cwd
	}

# ---------------------------------------------------------------------------
# Phase 2 Commands — Investigation
# ---------------------------------------------------------------------------

func _run_grep(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("grep: missing pattern or file", cwd)

	var pattern := str(args[0]).to_lower()
	var file_path := _resolve_path(cwd, str(args[1]))
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	var lines := content.split("\n")
	var matching_lines: Array[String] = []
	for line_idx in range(lines.size()):
		var line := str(lines[line_idx])
		if line.to_lower().contains(pattern):
			matching_lines.append("%d: %s" % [line_idx + 1, line])

	var match_count := matching_lines.size()
	var output := "No matches found."
	if match_count > 0:
		output = "\n".join(matching_lines)

	return {
		"ok": true,
		"output": output,
		"cwd": cwd,
		"match_count": match_count
	}

func _run_sort(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("sort: missing operand", cwd)

	var file_path := _resolve_path(cwd, str(args[0]))
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	var lines := Array(content.split("\n"))
	lines.sort()

	return {
		"ok": true,
		"output": "\n".join(lines),
		"cwd": cwd
	}

func _run_diff(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("diff: missing operand", cwd)

	var path_a := _resolve_path(cwd, str(args[0]))
	var path_b := _resolve_path(cwd, str(args[1]))

	var result_a := _get_file_content(tree, path_a)
	if not result_a.get("ok", false):
		return _error(str(result_a.get("error", "")), cwd)

	var result_b := _get_file_content(tree, path_b)
	if not result_b.get("ok", false):
		return _error(str(result_b.get("error", "")), cwd)

	var content_a := str(result_a.get("content", ""))
	var content_b := str(result_b.get("content", ""))

	if content_a == content_b:
		return {
			"ok": true,
			"output": "Files are identical.",
			"cwd": cwd
		}

	# Simple diff: show lines only in file1 with "< " and lines only in file2
	# with "> ". Uses a set-based approach for a basic comparison.
	var lines_a := Array(content_a.split("\n"))
	var lines_b := Array(content_b.split("\n"))

	var set_b := {}
	for line in lines_b:
		set_b[str(line)] = true
	var set_a := {}
	for line in lines_a:
		set_a[str(line)] = true

	var diff_lines: Array[String] = []
	for line in lines_a:
		if not set_b.has(str(line)):
			diff_lines.append("< %s" % str(line))
	for line in lines_b:
		if not set_a.has(str(line)):
			diff_lines.append("> %s" % str(line))

	var output := "\n".join(diff_lines)
	if output.is_empty():
		output = "Files are identical."

	return {
		"ok": true,
		"output": output,
		"cwd": cwd
	}

func _run_uniq(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("uniq: missing operand", cwd)

	var file_path := _resolve_path(cwd, str(args[0]))
	var result := _get_file_content(tree, file_path)
	if not result.get("ok", false):
		return _error(str(result.get("error", "")), cwd)

	var content := str(result.get("content", ""))
	var lines := content.split("\n")
	var deduped: Array[String] = []
	var previous := ""
	for i in range(lines.size()):
		var line := str(lines[i])
		if i == 0 or line != previous:
			deduped.append(line)
		previous = line

	return {
		"ok": true,
		"output": "\n".join(deduped),
		"cwd": cwd
	}

# ---------------------------------------------------------------------------
# Phase 3 Commands — Permissions
# ---------------------------------------------------------------------------

func _run_chmod(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("chmod: missing operand", cwd)

	var mode_arg := str(args[0])
	var file_path := _resolve_path(cwd, str(args[1]))
	var node := _get_node(tree, file_path)
	if node.is_empty():
		return _error("chmod: cannot access '%s': No such file or directory" % str(args[1]), cwd)

	var current_perms := str(node.get("permissions", "rw-r--r--"))

	# Check if the mode_arg is octal (e.g. "755") or symbolic (e.g. "+x", "-w").
	if mode_arg.is_valid_int() and mode_arg.length() == 3:
		# Octal mode: convert each digit to rwx triplet.
		var result_perms := ""
		for ch in mode_arg:
			var digit := int(ch)
			result_perms += "r" if digit & 4 else "-"
			result_perms += "w" if digit & 2 else "-"
			result_perms += "x" if digit & 1 else "-"
		node["permissions"] = result_perms
	elif mode_arg.length() == 2 and mode_arg[0] in ["+", "-"]:
		# Symbolic mode: apply +/-rwx to all three triplets.
		var adding := mode_arg[0] == "+"
		var perm_char := mode_arg[1]
		if perm_char not in ["r", "w", "x"]:
			return _error("chmod: invalid mode: '%s'" % mode_arg, cwd)
		# Map permission character to its position within each triplet.
		var offset := 0
		match perm_char:
			"r":
				offset = 0
			"w":
				offset = 1
			"x":
				offset = 2
		# Apply to all three triplets (owner, group, other).
		var chars: Array[String] = []
		for i in range(current_perms.length()):
			chars.append(current_perms[i])
		# Pad to 9 chars if needed.
		while chars.size() < 9:
			chars.append("-")
		for triplet_start: int in [0, 3, 6]:
			var idx: int = triplet_start + offset
			if idx < chars.size():
				if adding:
					chars[idx] = perm_char
				else:
					chars[idx] = "-"
		node["permissions"] = "".join(chars)
	else:
		return _error("chmod: invalid mode: '%s'" % mode_arg, cwd)

	var file_name := _basename(file_path)
	return {
		"ok": true,
		"output": "Changed permissions of %s to %s" % [file_name, str(node.get("permissions", ""))],
		"cwd": cwd
	}

func _run_chown(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("chown: missing operand", cwd)

	var new_owner := str(args[0])
	var file_path := _resolve_path(cwd, str(args[1]))
	var node := _get_node(tree, file_path)
	if node.is_empty():
		return _error("chown: cannot access '%s': No such file or directory" % str(args[1]), cwd)

	node["owner"] = new_owner
	var file_name := _basename(file_path)
	return {
		"ok": true,
		"output": "Changed owner of %s to %s" % [file_name, new_owner],
		"cwd": cwd
	}

func _run_sudo(tree: Dictionary, cwd: String, args: Array, context: Dictionary) -> Dictionary:
	if args.is_empty():
		return _error("sudo: missing command", cwd)

	# Build the inner command string from the remaining args.
	var inner_parts: Array[String] = []
	for arg in args:
		inner_parts.append(str(arg))
	var inner_command := " ".join(inner_parts)

	# Create an elevated context and re-execute the inner command.
	var elevated_context := context.duplicate(true)
	elevated_context["elevated"] = true
	elevated_context["cwd"] = cwd
	elevated_context["filesystem"] = tree

	var inner_result := execute(inner_command, elevated_context)

	# Prefix output to indicate sudo usage.
	var output := str(inner_result.get("output", ""))
	return {
		"ok": inner_result.get("ok", false),
		"output": output,
		"cwd": str(inner_result.get("cwd", cwd))
	}

func _run_su(cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return _error("su: missing username", cwd)

	var new_user := str(args[0])
	GameState.profile["switched_user"] = new_user
	return {
		"ok": true,
		"output": "Switched to user %s" % new_user,
		"cwd": cwd
	}

# ---------------------------------------------------------------------------
# Phase 3 Commands — Plumbing
# ---------------------------------------------------------------------------

func _run_pipe(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.is_empty():
		return {
			"ok": true,
			"output": "pipe chains two commands together. The output of the first command becomes the input for the second.\nIn a real terminal you would write: command1 | command2\nUsage: pipe ls grep pattern",
			"cwd": cwd
		}

	# Simplified pipe: pipe cmd1 cmd2_name [cmd2_arg...]
	# e.g. "pipe ls grep pattern" -> run ls, then filter its output with the pattern.
	if args.size() < 2:
		return _error("pipe: need at least two commands to pipe", cwd)

	# Run the first command.
	var first_cmd := str(args[0])
	var first_result := execute(first_cmd, {"cwd": cwd, "filesystem": tree})
	if not first_result.get("ok", false):
		return {
			"ok": false,
			"output": str(first_result.get("output", "")),
			"cwd": cwd
		}

	var first_output := str(first_result.get("output", ""))

	# The second command name and optional args.
	var second_cmd_name := str(args[1])
	var second_args: Array[String] = []
	for i in range(2, args.size()):
		second_args.append(str(args[i]))

	# Apply the second command as a filter on the first output.
	match second_cmd_name:
		"grep":
			if second_args.is_empty():
				return _error("pipe: grep requires a pattern", cwd)
			var pattern := second_args[0].to_lower()
			var lines := first_output.split("\n")
			var matching: Array[String] = []
			for line in lines:
				if str(line).to_lower().contains(pattern):
					matching.append(str(line))
			var output := "No matches found."
			if not matching.is_empty():
				output = "\n".join(matching)
			return {
				"ok": true,
				"output": output,
				"cwd": cwd
			}
		"sort":
			var lines := Array(first_output.split("\n"))
			lines.sort()
			return {
				"ok": true,
				"output": "\n".join(lines),
				"cwd": cwd
			}
		"uniq":
			var lines := first_output.split("\n")
			var deduped: Array[String] = []
			var previous := ""
			for i in range(lines.size()):
				var line := str(lines[i])
				if i == 0 or line != previous:
					deduped.append(line)
				previous = line
			return {
				"ok": true,
				"output": "\n".join(deduped),
				"cwd": cwd
			}
		"wc":
			var lines := first_output.split("\n")
			var line_count := lines.size()
			var word_count := 0
			for line in lines:
				word_count += str(line).split(" ", false).size()
			var char_count := first_output.length()
			return {
				"ok": true,
				"output": "  %d  %d  %d" % [line_count, word_count, char_count],
				"cwd": cwd
			}
		"head":
			var count := 10
			if not second_args.is_empty() and str(second_args[0]).is_valid_int():
				count = int(str(second_args[0]))
			var lines := first_output.split("\n")
			var taken := lines.slice(0, mini(count, lines.size()))
			return {
				"ok": true,
				"output": "\n".join(taken),
				"cwd": cwd
			}
		"tail":
			var count := 10
			if not second_args.is_empty() and str(second_args[0]).is_valid_int():
				count = int(str(second_args[0]))
			var lines := first_output.split("\n")
			var start_idx := maxi(0, lines.size() - count)
			var taken := lines.slice(start_idx, lines.size())
			return {
				"ok": true,
				"output": "\n".join(taken),
				"cwd": cwd
			}
		_:
			return _error("pipe: unsupported second command '%s'" % second_cmd_name, cwd)

func _run_redirect(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("redirect: usage: redirect \"command args\" filename", cwd)

	# Last argument is the target filename; everything before is the command.
	var target_file := str(args[args.size() - 1])
	var cmd_parts: Array[String] = []
	for i in range(0, args.size() - 1):
		cmd_parts.append(str(args[i]))
	var inner_command := " ".join(cmd_parts)

	var cmd_result := execute(inner_command, {"cwd": cwd, "filesystem": tree})
	if not cmd_result.get("ok", false):
		return {
			"ok": false,
			"output": str(cmd_result.get("output", "")),
			"cwd": cwd
		}

	var output_text := str(cmd_result.get("output", ""))
	var file_path := _resolve_path(cwd, target_file)
	var parent_path := _parent_path(file_path)
	var file_name := _basename(file_path)

	var parent_node := _get_node(tree, parent_path)
	if parent_node.is_empty() or str(parent_node.get("type", "")) != "dir":
		return _error("redirect: cannot create '%s': No such file or directory" % target_file, cwd)

	var children: Dictionary = parent_node.get("children", {})
	if children.has(file_name):
		children[file_name]["content"] = output_text
	else:
		children[file_name] = {
			"name": file_name,
			"type": "file",
			"kind": "text",
			"display_name": file_name,
			"content": output_text
		}
		parent_node["children"] = children

	return {
		"ok": true,
		"output": "Output written to %s" % file_name,
		"cwd": cwd
	}

func _run_append(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("append: usage: append \"command args\" filename", cwd)

	# Last argument is the target filename; everything before is the command.
	var target_file := str(args[args.size() - 1])
	var cmd_parts: Array[String] = []
	for i in range(0, args.size() - 1):
		cmd_parts.append(str(args[i]))
	var inner_command := " ".join(cmd_parts)

	var cmd_result := execute(inner_command, {"cwd": cwd, "filesystem": tree})
	if not cmd_result.get("ok", false):
		return {
			"ok": false,
			"output": str(cmd_result.get("output", "")),
			"cwd": cwd
		}

	var output_text := str(cmd_result.get("output", ""))
	var file_path := _resolve_path(cwd, target_file)
	var parent_path := _parent_path(file_path)
	var file_name := _basename(file_path)

	var parent_node := _get_node(tree, parent_path)
	if parent_node.is_empty() or str(parent_node.get("type", "")) != "dir":
		return _error("append: cannot create '%s': No such file or directory" % target_file, cwd)

	var children: Dictionary = parent_node.get("children", {})
	if children.has(file_name):
		var existing_content := str(children[file_name].get("content", ""))
		if existing_content.is_empty():
			children[file_name]["content"] = output_text
		else:
			children[file_name]["content"] = existing_content + "\n" + output_text
	else:
		children[file_name] = {
			"name": file_name,
			"type": "file",
			"kind": "text",
			"display_name": file_name,
			"content": output_text
		}
		parent_node["children"] = children

	return {
		"ok": true,
		"output": "Output appended to %s" % file_name,
		"cwd": cwd
	}

func _run_tee(tree: Dictionary, cwd: String, args: Array) -> Dictionary:
	if args.size() < 2:
		return _error("tee: usage: tee \"command args\" filename", cwd)

	# Last argument is the target filename; everything before is the command.
	var target_file := str(args[args.size() - 1])
	var cmd_parts: Array[String] = []
	for i in range(0, args.size() - 1):
		cmd_parts.append(str(args[i]))
	var inner_command := " ".join(cmd_parts)

	var cmd_result := execute(inner_command, {"cwd": cwd, "filesystem": tree})
	if not cmd_result.get("ok", false):
		return {
			"ok": false,
			"output": str(cmd_result.get("output", "")),
			"cwd": cwd
		}

	var output_text := str(cmd_result.get("output", ""))
	var file_path := _resolve_path(cwd, target_file)
	var parent_path := _parent_path(file_path)
	var file_name := _basename(file_path)

	var parent_node := _get_node(tree, parent_path)
	if parent_node.is_empty() or str(parent_node.get("type", "")) != "dir":
		return _error("tee: cannot create '%s': No such file or directory" % target_file, cwd)

	var children: Dictionary = parent_node.get("children", {})
	if children.has(file_name):
		children[file_name]["content"] = output_text
	else:
		children[file_name] = {
			"name": file_name,
			"type": "file",
			"kind": "text",
			"display_name": file_name,
			"content": output_text
		}
		parent_node["children"] = children

	# tee returns the output to the terminal AND writes it to the file.
	return {
		"ok": true,
		"output": output_text + "\n(Also written to %s)" % file_name,
		"cwd": cwd
	}

# ---------------------------------------------------------------------------
# File Content Helper
# ---------------------------------------------------------------------------

func _get_file_content(tree: Dictionary, path: String) -> Dictionary:
	var node := _get_node(tree, path)
	if node.is_empty():
		# Determine which command prefix to use from the path basename.
		return {
			"ok": false,
			"content": "",
			"error": "cat: %s: No such file or directory" % _basename(path)
		}
	if str(node.get("type", "")) == "dir":
		return {
			"ok": false,
			"content": "",
			"error": "cat: %s: Is a directory" % _basename(path)
		}
	var content := str(node.get("content", ""))
	if content.is_empty():
		content = "This file appears to be empty."
	return {
		"ok": true,
		"content": content,
		"error": ""
	}

# ---------------------------------------------------------------------------
# Shared Helpers
# ---------------------------------------------------------------------------

func _error(message: String, cwd: String) -> Dictionary:
	return {
		"ok": false,
		"output": message,
		"cwd": cwd
	}

func _extract_cwd(context: Dictionary) -> String:
	if context.has("cwd"):
		return str(context.get("cwd", GameState.get_current_directory()))
	return GameState.get_current_directory()

func _move_node(tree: Dictionary, source_path: String, destination_path: String) -> Dictionary:
	var source_parent_path := _parent_path(source_path)
	var source_name := _basename(source_path)
	var source_parent := _get_node(tree, source_parent_path)
	if source_parent.is_empty():
		return {"ok": false, "error": "mv: missing source parent"}

	var source_children: Dictionary = source_parent.get("children", {})
	if not source_children.has(source_name):
		return {"ok": false, "error": "mv: cannot stat '%s': No such file or directory" % source_path}

	var moving_node: Dictionary = source_children[source_name]
	var destination_node := _get_node(tree, destination_path)

	var final_parent_path := ""
	var final_name := ""
	if not destination_node.is_empty() and str(destination_node.get("type", "")) == "dir":
		final_parent_path = destination_path
		final_name = source_name
	else:
		final_parent_path = _parent_path(destination_path)
		final_name = _basename(destination_path)

	var final_parent := _get_node(tree, final_parent_path)
	if final_parent.is_empty() or str(final_parent.get("type", "")) != "dir":
		return {"ok": false, "error": "mv: target parent does not exist"}

	var final_children: Dictionary = final_parent.get("children", {})
	if final_children.has(final_name):
		return {"ok": false, "error": "mv: target already exists"}

	source_children.erase(source_name)
	moving_node["name"] = final_name
	final_children[final_name] = moving_node
	source_parent["children"] = source_children
	final_parent["children"] = final_children

	return {
		"ok": true,
		"name": final_name,
		"final_path": _join_path(final_parent_path, final_name)
	}

func _resolve_path(cwd: String, raw_path: String) -> String:
	if raw_path.is_empty():
		return cwd

	var tokens: Array[String] = []
	if raw_path.begins_with("/"):
		tokens = []
	else:
		tokens = _split_path(cwd)

	for segment in raw_path.split("/", false):
		var token := str(segment)
		if token.is_empty() or token == ".":
			continue
		if token == "..":
			if not tokens.is_empty():
				tokens.pop_back()
		else:
			tokens.append(token)

	if tokens.is_empty():
		return "/"
	return "/%s" % "/".join(tokens)

func _split_path(path: String) -> Array[String]:
	if path == "/":
		return []
	var tokens: Array[String] = []
	for segment in path.split("/", false):
		if not str(segment).is_empty():
			tokens.append(str(segment))
	return tokens

func _basename(path: String) -> String:
	if path == "/":
		return "/"
	var segments := _split_path(path)
	if segments.is_empty():
		return "/"
	return segments[-1]

func _parent_path(path: String) -> String:
	if path == "/":
		return "/"
	var segments := _split_path(path)
	if segments.size() <= 1:
		return "/"
	segments.resize(segments.size() - 1)
	return "/%s" % "/".join(segments)

func _join_path(parent_path: String, child_name: String) -> String:
	if parent_path == "/":
		return "/%s" % child_name
	return "%s/%s" % [parent_path, child_name]

func _get_node(tree: Dictionary, absolute_path: String) -> Dictionary:
	if absolute_path == "/":
		return tree

	var node := tree
	for segment in _split_path(absolute_path):
		var children: Dictionary = node.get("children", {})
		if not children.has(segment):
			return {}
		node = children[segment]
	return node

func _ensure_dir(tree: Dictionary, absolute_path: String) -> void:
	if absolute_path == "/":
		return

	var node := tree
	for segment in _split_path(absolute_path):
		var children: Dictionary = node.get("children", {})
		if not children.has(segment):
			children[segment] = _make_dir(segment)
			node["children"] = children
		node = children[segment]

func _add_file(tree: Dictionary, absolute_path: String, file_def: Dictionary) -> void:
	var parent_path := _parent_path(absolute_path)
	var file_name := _basename(absolute_path)
	_ensure_dir(tree, parent_path)
	var parent := _get_node(tree, parent_path)
	var children: Dictionary = parent.get("children", {})
	var new_node := {
		"name": file_name,
		"type": str(file_def.get("type", "file")),
		"kind": str(file_def.get("kind", "generic")),
		"display_name": str(file_def.get("display_name", file_name))
	}
	if file_def.has("content"):
		new_node["content"] = str(file_def.get("content", ""))
	if file_def.has("permissions"):
		new_node["permissions"] = str(file_def.get("permissions", ""))
	if file_def.has("owner"):
		new_node["owner"] = str(file_def.get("owner", ""))
	children[file_name] = new_node
	parent["children"] = children

func _make_dir(dir_name: String) -> Dictionary:
	return {
		"name": dir_name,
		"type": "dir",
		"children": {}
	}

func _helper_entry_tag(entry: Dictionary) -> String:
	if str(entry.get("type", "")) == "dir":
		return "[dir]"

	match str(entry.get("kind", "generic")):
		"text":
			return "[txt]"
		"image":
			return "[img]"
		"audio":
			return "[aud]"
		_:
			return "[file]"
