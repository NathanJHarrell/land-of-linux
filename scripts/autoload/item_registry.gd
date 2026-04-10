extends Node

## Central registry for all item definitions loaded from module items.json files.
## Pure data system — no UI, no inventory management.

signal items_loaded

var _items: Dictionary = {}  # item_id -> item data Dictionary


func _ready() -> void:
	_load_from_modules()


## Load all items from every registered module's items.json "items" key.
func _load_from_modules() -> void:
	for module_id in ModuleRegistry.modules.keys():
		var items_data = ModuleRegistry.get_content(module_id, "items")
		if items_data is Dictionary:
			_load_items_dict(items_data)
		elif items_data is Array:
			_load_items_array(items_data)
	emit_signal("items_loaded")


## Load items when they are stored as a flat dict keyed by item_id (current format).
func _load_items_dict(data: Dictionary) -> void:
	# The current items.json stores items as { "item_id": { ... } } at the top level.
	# The design doc schema stores them under a nested "items" key as an array.
	# Support both: if there is an "items" key that is an Array, use that.
	if data.has("items") and data["items"] is Array:
		_load_items_array(data["items"])
		return

	# Otherwise treat every entry whose value is a Dictionary with an "id" key as an item.
	for key in data.keys():
		if key == "loot_tables":
			continue
		var entry: Variant = data[key]
		if entry is Dictionary:
			var item: Dictionary = entry.duplicate(true)
			if not item.has("id"):
				item["id"] = key
			register_item(item)


func _load_items_array(items_array: Array) -> void:
	for entry in items_array:
		if entry is Dictionary and entry.has("id"):
			register_item(entry.duplicate(true))


## Register a single item definition. Overwrites if an item with the same id exists.
func register_item(item_data: Dictionary) -> void:
	var item_id := str(item_data.get("id", ""))
	if item_id.is_empty():
		push_warning("ItemRegistry: cannot register item without an 'id' field")
		return
	_items[item_id] = item_data


## Return the full item definition for a given id, or an empty Dictionary if not found.
func get_item(item_id: String) -> Dictionary:
	return _items.get(item_id, {})


## Return all items matching a given type (tool, material, token, cosmetic, etc.).
func get_items_by_type(type: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for item in _items.values():
		if str(item.get("type", "")) == type:
			results.append(item)
	return results


## Return all items associated with a given skill_id.
func get_items_by_skill(skill_id: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for item in _items.values():
		if str(item.get("skill", "")) == skill_id:
			results.append(item)
	return results


## Return the tool item definition for a given command_id, or empty Dictionary.
func get_command_tool(command_id: String) -> Dictionary:
	for item in _items.values():
		if str(item.get("type", "")) == "tool" and str(item.get("command", "")) == command_id:
			return item
	return {}


## Check whether an item id is registered.
func has_item(item_id: String) -> bool:
	return _items.has(item_id)


## Return every registered item id.
func get_all_item_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _items.keys():
		ids.append(str(key))
	return ids
