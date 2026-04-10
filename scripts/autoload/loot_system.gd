extends Node

## Loot table system — loads tables from module items.json files and rolls
## weighted random loot with growth-stage rarity bonuses.
## Pure data/logic system with no UI.

signal loot_dropped(items: Array)

## Rarity tier constants.
const COMMON := "common"
const RARE := "rare"
const LEGENDARY := "legendary"
const MYTHIC := "mythic"

## Rarity tiers that receive the growth-stage weight multiplier.
const BOOSTED_RARITIES := [RARE, LEGENDARY, MYTHIC]

## Growth-stage rarity multipliers — higher stage increases weight of rare+ entries.
const GROWTH_STAGE_MULTIPLIERS := {
	"tiny_pup": 1.0,
	"young_pup": 1.2,
	"brave_dog": 1.5,
	"wise_dog": 2.0,
	"elder_guide": 2.5,
	"ascended_guide": 3.0,
	"mythic_guardian": 4.0,
}

var _tables: Dictionary = {}  # table_id -> table data Dictionary


func _ready() -> void:
	_load_from_modules()


## Load loot tables from every registered module's items.json "loot_tables" key.
func _load_from_modules() -> void:
	for module_id in ModuleRegistry.modules.keys():
		var items_data = ModuleRegistry.get_content(module_id, "items")
		if not items_data is Dictionary:
			continue
		var tables = items_data.get("loot_tables", {})
		if not tables is Dictionary:
			continue
		for table_id in tables.keys():
			var table = tables[table_id]
			if table is Dictionary:
				register_loot_table(table_id, table.duplicate(true))


## Register (or overwrite) a loot table definition.
func register_loot_table(table_id: String, table_data: Dictionary) -> void:
	_tables[table_id] = table_data


## Check whether a table id is registered.
func has_table(table_id: String) -> bool:
	return _tables.has(table_id)


## Roll loot from the given table, applying growth-stage rarity bonuses.
## Returns an array of result dictionaries: { item_id, qty, rarity }.
func roll_loot(table_id: String, growth_stage: String = "") -> Array[Dictionary]:
	var results: Array[Dictionary] = []

	var table: Dictionary = _tables.get(table_id, {})
	if table.is_empty():
		push_warning("LootSystem: unknown loot table '%s'" % table_id)
		return results

	var rolls := int(table.get("rolls", 1))
	var entries: Array = table.get("entries", [])
	if entries.is_empty():
		return results

	var rarity_mult := _get_rarity_multiplier(growth_stage)

	for _roll_index in range(rolls):
		var picked := _pick_entry(entries, rarity_mult)
		if picked.is_empty():
			continue

		var item_id := str(picked.get("item_id", ""))
		if item_id.is_empty() or item_id == "nothing":
			continue

		var min_qty := int(picked.get("min_qty", 1))
		var max_qty := int(picked.get("max_qty", min_qty))
		if max_qty < min_qty:
			max_qty = min_qty
		var qty := randi_range(min_qty, max_qty)

		results.append({
			"item_id": item_id,
			"qty": qty,
			"rarity": str(picked.get("rarity", COMMON)),
		})

	if not results.is_empty():
		emit_signal("loot_dropped", results)

	return results


## Pick a single entry from the entries array using weighted random selection.
## The rarity_mult increases the weight of entries with a boosted rarity tier.
func _pick_entry(entries: Array, rarity_mult: float) -> Dictionary:
	var adjusted_weights: Array[float] = []
	var total_weight := 0.0

	for entry in entries:
		var base_weight := float(entry.get("weight", 0))
		var rarity := str(entry.get("rarity", COMMON))
		var weight := base_weight
		if rarity in BOOSTED_RARITIES and rarity_mult > 1.0:
			weight = base_weight * rarity_mult
		adjusted_weights.append(weight)
		total_weight += weight

	if total_weight <= 0.0:
		return {}

	var roll := randf() * total_weight
	var cumulative := 0.0
	for i in range(entries.size()):
		cumulative += adjusted_weights[i]
		if roll <= cumulative:
			return entries[i]

	# Fallback — should not reach here but return the last entry if it does.
	return entries[entries.size() - 1]


## Return the rarity multiplier for a given growth stage. Defaults to 1.0.
func _get_rarity_multiplier(growth_stage: String) -> float:
	if growth_stage.is_empty():
		return 1.0
	return float(GROWTH_STAGE_MULTIPLIERS.get(growth_stage, 1.0))


## Return all registered table ids.
func get_all_table_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _tables.keys():
		ids.append(str(key))
	return ids


## Return the raw table definition for inspection/debugging.
func get_table(table_id: String) -> Dictionary:
	return _tables.get(table_id, {})
