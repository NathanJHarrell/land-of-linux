extends RefCounted
class_name UIText

static func command(command_id: String) -> String:
	return "[%s]" % command_id

static func path(path_text: String) -> String:
	return "<%s>" % path_text

static func command_list(command_ids: Array) -> String:
	var parts: Array[String] = []
	for command_id in command_ids:
		parts.append(command(str(command_id)))
	return ", ".join(parts)
