## Paints TileMapLayer backgrounds and objects for each zone using the Kenney Tiny Town tileset.
## Usage: call ZoneTilemapPainter.setup_zone_background(parent_node, "forest")
## This creates TileMapLayers as the first children, sets up the tileset from code,
## and paints the appropriate tiles for the zone type.
class_name ZoneTilemapPainter

## Tile atlas coordinates (col, row) for the Kenney Tiny Town tilemap_packed.png.
## The packed tilemap is 12 columns x 11 rows, 16x16 tiles, NO separation.
## Verified tile-by-tile against individual PNGs and pixel color analysis.

# --- Row 0: Grass (cols 0-2) + trees (cols 3-11) ---
const GRASS_PLAIN := Vector2i(0, 0)       # bright green grass
const GRASS_ALT_1 := Vector2i(1, 0)       # green grass variant
const GRASS_ALT_2 := Vector2i(2, 0)       # yellow-green grass variant
const SMALL_TREE_AUTUMN := Vector2i(3, 0) # small golden/autumn tree (partially transparent)
const SMALL_TREE_GREEN := Vector2i(4, 0)  # small green tree
const TALL_CONIFER := Vector2i(5, 0)      # taller green conifer
const TREE_TOP_L := Vector2i(6, 0)
const TREE_TOP_M := Vector2i(7, 0)
const TREE_TOP_R := Vector2i(8, 0)
const AUTUMN_TOP_L := Vector2i(9, 0)
const AUTUMN_TOP_M := Vector2i(10, 0)
const AUTUMN_TOP_R := Vector2i(11, 0)

# --- Row 1: Dirt paths (cols 0-2) + tree trunks (cols 3-11) ---
const DIRT_PATH := Vector2i(0, 1)          # dirt path with grass edges
const DIRT_PATH_ALT := Vector2i(1, 1)      # dirt path variant (brighter)
const DIRT_PATH_ALT2 := Vector2i(2, 1)     # dirt path variant (same tone as col 0)
const SMALL_TRUNK_GOLD := Vector2i(3, 1)   # trunk for small golden tree
const SMALL_TRUNK_GREEN := Vector2i(4, 1)  # trunk for small green tree
const TREE_BOT_L := Vector2i(6, 1)
const TREE_BOT_M := Vector2i(7, 1)
const TREE_BOT_R := Vector2i(8, 1)
const AUTUMN_BOT_L := Vector2i(9, 1)
const AUTUMN_BOT_M := Vector2i(10, 1)
const AUTUMN_BOT_R := Vector2i(11, 1)

# --- Row 2: Dirt/sand (cols 0-2) + nature details ---
const DIRT_PLAIN := Vector2i(0, 2)         # dirt/sand area
const DIRT_ALT := Vector2i(1, 2)           # brighter dirt variant
const DIRT_PLAIN_2 := Vector2i(2, 2)       # dirt/sand (same as col 0)
const MUSHROOM := Vector2i(5, 2)           # red mushroom cap

# --- Row 3: Dirt paths wide (cols 0-7) + fences (cols 8-11) ---
const DIRT_GRASS_EDGE := Vector2i(0, 3)    # dirt-to-grass transition
const DIRT_WIDE := Vector2i(1, 3)          # wide dirt
const FENCE_L := Vector2i(8, 3)            # wooden fence left section
const FENCE_M := Vector2i(9, 3)            # wooden fence middle
const FENCE_R := Vector2i(10, 3)           # wooden fence right/gate
const FENCE_POST := Vector2i(11, 3)        # single fence post

# --- Row 4: Roof tiles ---
# Cols 0-3: grey/blue slate roof
const ROOF_GREY := Vector2i(0, 4)          # grey slate roof plain
const ROOF_GREY_WIN := Vector2i(1, 4)      # grey roof with dormer window
const ROOF_GREY_ALT := Vector2i(2, 4)      # grey roof variant
const ROOF_GREY_DARK := Vector2i(3, 4)     # grey roof darker variant
# Cols 4-6: red/brick roof
const ROOF_RED := Vector2i(4, 4)           # red brick roof plain
const ROOF_RED_WIN := Vector2i(5, 4)       # red roof with dormer window
const ROOF_RED_ALT := Vector2i(6, 4)       # red roof variant

# --- Row 5: Peaked gables (triangular roof peaks) ---
# Cols 0-2: grey gable (left slope, center peak, right slope)
const GABLE_GREY_L := Vector2i(0, 5)       # grey gable left slope
const GABLE_GREY := Vector2i(1, 5)         # grey gable center peak
const GABLE_GREY_R := Vector2i(2, 5)       # grey gable right slope
# Cols 4-6: red gable (left slope, center peak, right slope)
const GABLE_RED_L := Vector2i(4, 5)        # red gable left slope
const GABLE_RED := Vector2i(5, 5)          # red gable center peak
const GABLE_RED_R := Vector2i(6, 5)        # red gable right slope

# --- Row 6: House walls ---
# Cols 0-3: brown wood walls
const WALL_BROWN_WIN := Vector2i(0, 6)     # brown wall with windows
const WALL_BROWN_PLAIN := Vector2i(1, 6)   # brown wall solid
const WALL_BROWN_DOOR := Vector2i(2, 6)    # brown wall with door opening
const WALL_BROWN_WIN_R := Vector2i(3, 6)   # brown wall with windows (right)
# Cols 4-7: grey stone walls
const WALL_GREY_WIN := Vector2i(4, 6)      # grey wall with windows
const WALL_GREY_PLAIN := Vector2i(5, 6)    # grey wall solid
const WALL_GREY_DOOR := Vector2i(6, 6)     # grey wall with door opening
const WALL_GREY_WIN_R := Vector2i(7, 6)    # grey wall with windows (right)

# --- Row 7: Lower walls ---
# Cols 0-3: brown lower walls (darker, with openings)
const WALL2_BROWN_WIN := Vector2i(0, 7)    # brown lower wall with window
const WALL2_BROWN := Vector2i(1, 7)        # brown lower wall plain
const WALL2_BROWN_2 := Vector2i(2, 7)      # brown lower wall variant
const WALL2_BROWN_3 := Vector2i(3, 7)      # brown lower wall variant
# Cols 4-5: grey lower walls
const WALL2_GREY_WIN := Vector2i(4, 7)     # grey lower wall with window
const WALL2_GREY := Vector2i(5, 7)         # grey lower wall plain
const SIGN_WOODEN := Vector2i(8, 7)        # wooden signpost on a post

# --- Row 8: Castle battlements + upper walls ---
const CASTLE_BATTLEMENT := Vector2i(0, 8)
const CASTLE_WALL := Vector2i(1, 8)
const CASTLE_BATTLEMENT_2 := Vector2i(2, 8)
const CASTLE_WALL_2 := Vector2i(3, 8)
const CASTLE_DOOR := Vector2i(5, 8)
const BUCKET := Vector2i(7, 8)

# --- Row 9: Castle archways + tools ---
const CASTLE_FLOOR_L := Vector2i(0, 9)
const CASTLE_FLOOR_R := Vector2i(1, 9)
const CASTLE_ARCH_L := Vector2i(2, 9)
const CASTLE_ARCH_M := Vector2i(3, 9)
const CASTLE_ARCH_R := Vector2i(4, 9)
const TOOL_HAMMER := Vector2i(6, 9)
const TOOL_FORK := Vector2i(7, 9)
const TOOL_KEY := Vector2i(8, 9)
const TOOL_SHIELD := Vector2i(9, 9)
const TOOL_WAND := Vector2i(11, 9)

# --- Row 10: More castle + items ---
const CASTLE_FLOOR_WALL := Vector2i(0, 10)
const CASTLE_WINDOW := Vector2i(3, 10)
const CHEST := Vector2i(4, 10)
const LAMP := Vector2i(5, 10)
const TOOL_AXE := Vector2i(6, 10)
const TOOL_SHOVEL := Vector2i(7, 10)

# Grid size: 30 columns x 18 rows covers 1920x1152 at 4x scale (64px per tile)
const GRID_COLS := 30
const GRID_ROWS := 18
const ATLAS_SOURCE_ID := 0


static func _build_tileset() -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)

	var atlas_source := TileSetAtlasSource.new()
	atlas_source.texture = load("res://assets/kenney_town/Tilemap/tilemap_packed.png")
	atlas_source.texture_region_size = Vector2i(16, 16)
	# tilemap_packed.png has NO separation (192 = 12*16, 176 = 11*16)
	atlas_source.separation = Vector2i(0, 0)

	for col: int in range(12):
		for row: int in range(11):
			atlas_source.create_tile(Vector2i(col, row))

	tile_set.add_source(atlas_source, ATLAS_SOURCE_ID)
	return tile_set


static func _create_layer(name_str: String, tile_set: TileSet, parent: Node2D, index: int) -> TileMapLayer:
	var tilemap := TileMapLayer.new()
	tilemap.name = name_str
	tilemap.scale = Vector2(4, 4)
	tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tilemap.tile_set = tile_set
	parent.add_child(tilemap)
	parent.move_child(tilemap, index)
	return tilemap


static func setup_zone_background(parent: Node2D, zone_type: String) -> TileMapLayer:
	var tile_set := _build_tileset()

	var bg := _create_layer("BackgroundTiles", tile_set, parent, 0)
	var obj := _create_layer("ObjectTiles", tile_set, parent, 1)

	match zone_type:
		"forest":
			_paint_forest(bg)
			_paint_forest_objects(obj)
		"swamp":
			_paint_swamp(bg)
			_paint_swamp_objects(obj)
		"castle":
			_paint_castle(bg)
			_paint_castle_objects(obj)

	return bg


# --- Helper painters ---

static func _paint_house_brown(tm: TileMapLayer, pos: Vector2i) -> void:
	# 3 wide x 3 tall brown wooden house with grey peaked roof
	# Row 0: grey slate roof
	tm.set_cell(pos, ATLAS_SOURCE_ID, ROOF_GREY)
	tm.set_cell(pos + Vector2i(1, 0), ATLAS_SOURCE_ID, ROOF_GREY_WIN)
	tm.set_cell(pos + Vector2i(2, 0), ATLAS_SOURCE_ID, ROOF_GREY)
	# Row 1: peaked gable (left slope, center peak, right slope)
	tm.set_cell(pos + Vector2i(0, 1), ATLAS_SOURCE_ID, GABLE_GREY_L)
	tm.set_cell(pos + Vector2i(1, 1), ATLAS_SOURCE_ID, GABLE_GREY)
	tm.set_cell(pos + Vector2i(2, 1), ATLAS_SOURCE_ID, GABLE_GREY_R)
	# Row 2: brown wood walls with door
	tm.set_cell(pos + Vector2i(0, 2), ATLAS_SOURCE_ID, WALL_BROWN_WIN)
	tm.set_cell(pos + Vector2i(1, 2), ATLAS_SOURCE_ID, WALL_BROWN_DOOR)
	tm.set_cell(pos + Vector2i(2, 2), ATLAS_SOURCE_ID, WALL_BROWN_WIN_R)


static func _paint_house_red(tm: TileMapLayer, pos: Vector2i) -> void:
	# 3 wide x 3 tall house with red brick roof and brown walls
	# Row 0: red brick roof
	tm.set_cell(pos, ATLAS_SOURCE_ID, ROOF_RED)
	tm.set_cell(pos + Vector2i(1, 0), ATLAS_SOURCE_ID, ROOF_RED_WIN)
	tm.set_cell(pos + Vector2i(2, 0), ATLAS_SOURCE_ID, ROOF_RED)
	# Row 1: red peaked gable
	tm.set_cell(pos + Vector2i(0, 1), ATLAS_SOURCE_ID, GABLE_RED_L)
	tm.set_cell(pos + Vector2i(1, 1), ATLAS_SOURCE_ID, GABLE_RED)
	tm.set_cell(pos + Vector2i(2, 1), ATLAS_SOURCE_ID, GABLE_RED_R)
	# Row 2: brown wood walls with door
	tm.set_cell(pos + Vector2i(0, 2), ATLAS_SOURCE_ID, WALL_BROWN_WIN)
	tm.set_cell(pos + Vector2i(1, 2), ATLAS_SOURCE_ID, WALL_BROWN_DOOR)
	tm.set_cell(pos + Vector2i(2, 2), ATLAS_SOURCE_ID, WALL_BROWN_WIN_R)


static func _paint_house_stone(tm: TileMapLayer, pos: Vector2i) -> void:
	# 3 wide x 3 tall stone house with grey roof and grey walls
	# Row 0: grey slate roof
	tm.set_cell(pos, ATLAS_SOURCE_ID, ROOF_GREY)
	tm.set_cell(pos + Vector2i(1, 0), ATLAS_SOURCE_ID, ROOF_GREY_WIN)
	tm.set_cell(pos + Vector2i(2, 0), ATLAS_SOURCE_ID, ROOF_GREY)
	# Row 1: grey peaked gable
	tm.set_cell(pos + Vector2i(0, 1), ATLAS_SOURCE_ID, GABLE_GREY_L)
	tm.set_cell(pos + Vector2i(1, 1), ATLAS_SOURCE_ID, GABLE_GREY)
	tm.set_cell(pos + Vector2i(2, 1), ATLAS_SOURCE_ID, GABLE_GREY_R)
	# Row 2: grey stone walls with door
	tm.set_cell(pos + Vector2i(0, 2), ATLAS_SOURCE_ID, WALL_GREY_WIN)
	tm.set_cell(pos + Vector2i(1, 2), ATLAS_SOURCE_ID, WALL_GREY_DOOR)
	tm.set_cell(pos + Vector2i(2, 2), ATLAS_SOURCE_ID, WALL_GREY_WIN_R)


static func _paint_tree_large(tm: TileMapLayer, pos: Vector2i, autumn: bool = false) -> void:
	if autumn:
		tm.set_cell(pos, ATLAS_SOURCE_ID, AUTUMN_TOP_L)
		tm.set_cell(pos + Vector2i(1, 0), ATLAS_SOURCE_ID, AUTUMN_TOP_M)
		tm.set_cell(pos + Vector2i(2, 0), ATLAS_SOURCE_ID, AUTUMN_TOP_R)
		tm.set_cell(pos + Vector2i(0, 1), ATLAS_SOURCE_ID, AUTUMN_BOT_L)
		tm.set_cell(pos + Vector2i(1, 1), ATLAS_SOURCE_ID, AUTUMN_BOT_M)
		tm.set_cell(pos + Vector2i(2, 1), ATLAS_SOURCE_ID, AUTUMN_BOT_R)
	else:
		tm.set_cell(pos, ATLAS_SOURCE_ID, TREE_TOP_L)
		tm.set_cell(pos + Vector2i(1, 0), ATLAS_SOURCE_ID, TREE_TOP_M)
		tm.set_cell(pos + Vector2i(2, 0), ATLAS_SOURCE_ID, TREE_TOP_R)
		tm.set_cell(pos + Vector2i(0, 1), ATLAS_SOURCE_ID, TREE_BOT_L)
		tm.set_cell(pos + Vector2i(1, 1), ATLAS_SOURCE_ID, TREE_BOT_M)
		tm.set_cell(pos + Vector2i(2, 1), ATLAS_SOURCE_ID, TREE_BOT_R)


static func _paint_fence(tm: TileMapLayer, start: Vector2i, length: int) -> void:
	for i: int in range(length):
		if i == 0:
			tm.set_cell(start + Vector2i(i, 0), ATLAS_SOURCE_ID, FENCE_L)
		elif i == length - 1:
			tm.set_cell(start + Vector2i(i, 0), ATLAS_SOURCE_ID, FENCE_POST)
		else:
			tm.set_cell(start + Vector2i(i, 0), ATLAS_SOURCE_ID, FENCE_M)


static func _paint_castle_wall_row(tm: TileMapLayer, row: int, col_start: int, col_end: int) -> void:
	for col: int in range(col_start, col_end):
		if col % 2 == 0:
			tm.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, CASTLE_BATTLEMENT)
		else:
			tm.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, CASTLE_WALL)


# --- Background painters (ground fill, paths) ---

static func _paint_forest(tilemap: TileMapLayer) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# Fill with grass
	for col: int in range(GRID_COLS):
		for row: int in range(GRID_ROWS):
			var choice: int = rng.randi_range(0, 12)
			var tile: Vector2i
			if choice < 7:
				tile = GRASS_PLAIN
			elif choice < 10:
				tile = GRASS_ALT_1
			elif choice < 12:
				tile = GRASS_ALT_2
			else:
				tile = GRASS_ALT_2
			tilemap.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, tile)

	# Main winding dirt path (top-left to bottom-right across expanded map)
	var path_tiles: Array[Vector2i] = [
		# Start near /var gate (top-left)
		Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 4),
		Vector2i(5, 5), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6),
		Vector2i(7, 7), Vector2i(8, 7), Vector2i(8, 8), Vector2i(9, 8),
		Vector2i(10, 8), Vector2i(10, 9), Vector2i(11, 9), Vector2i(12, 9),
		Vector2i(12, 10), Vector2i(13, 10), Vector2i(13, 11), Vector2i(14, 11),
		Vector2i(15, 11), Vector2i(15, 12), Vector2i(16, 12), Vector2i(17, 12),
		Vector2i(17, 13), Vector2i(18, 13), Vector2i(19, 13), Vector2i(20, 13),
		Vector2i(21, 13), Vector2i(22, 12), Vector2i(23, 12), Vector2i(24, 12),
		Vector2i(25, 12),
	]
	for cell: Vector2i in path_tiles:
		var dirt_tile: Vector2i = DIRT_PATH if rng.randi_range(0, 1) == 0 else DIRT_PATH_ALT
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, dirt_tile)

	# Side path to Bob and houses area
	var side_path: Array[Vector2i] = [
		Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5),
		Vector2i(9, 5), Vector2i(10, 5), Vector2i(10, 4), Vector2i(10, 3),
	]
	for cell: Vector2i in side_path:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH_ALT)

	# Branch path to /etc gate (top-right)
	var etc_path: Array[Vector2i] = [
		Vector2i(10, 3), Vector2i(11, 3), Vector2i(12, 3), Vector2i(13, 3),
		Vector2i(14, 3), Vector2i(15, 3), Vector2i(16, 3), Vector2i(17, 3),
		Vector2i(18, 3), Vector2i(19, 3), Vector2i(20, 3), Vector2i(21, 3),
		Vector2i(22, 3), Vector2i(23, 3), Vector2i(24, 3), Vector2i(25, 3),
		Vector2i(26, 3), Vector2i(27, 3),
	]
	for cell: Vector2i in etc_path:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH)

	# Branch path to /tmp gate (bottom-right)
	var tmp_path: Array[Vector2i] = [
		Vector2i(25, 12), Vector2i(26, 13), Vector2i(27, 14), Vector2i(27, 15),
		Vector2i(27, 16),
	]
	for cell: Vector2i in tmp_path:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH)


static func _paint_swamp(tilemap: TileMapLayer) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77

	# Fill with dirt/mud (no dark grass in this tileset — use dirt paths)
	for col: int in range(GRID_COLS):
		for row: int in range(GRID_ROWS):
			var choice: int = rng.randi_range(0, 8)
			var tile: Vector2i
			if choice < 3:
				tile = GRASS_PLAIN
			elif choice < 5:
				tile = GRASS_ALT_2
			elif choice < 7:
				tile = DIRT_PLAIN
			else:
				tile = DIRT_ALT
			tilemap.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, tile)

	# Muddy stream — use dirt path tiles in a band across the middle
	for col: int in range(GRID_COLS):
		var stream_row: int = 6
		if col % 3 == 0:
			stream_row = 5
		elif col % 3 == 2:
			stream_row = 7
		tilemap.set_cell(Vector2i(col, stream_row), ATLAS_SOURCE_ID, DIRT_GRASS_EDGE)
		if rng.randi_range(0, 1) == 0:
			tilemap.set_cell(Vector2i(col, stream_row - 1), ATLAS_SOURCE_ID, DIRT_PLAIN)

	# Bog pools (darker dirt patches to represent boggy areas)
	var bog_pools: Array[Vector2i] = [
		Vector2i(3, 2), Vector2i(4, 2), Vector2i(3, 3),
		Vector2i(14, 1), Vector2i(15, 1), Vector2i(14, 2),
		Vector2i(8, 9), Vector2i(9, 9), Vector2i(9, 10),
		Vector2i(17, 8), Vector2i(18, 8),
	]
	for cell: Vector2i in bog_pools:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_ALT)

	# Boardwalk path
	var boardwalk: Array[Vector2i] = [
		Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 8), Vector2i(4, 7),
		Vector2i(5, 6), Vector2i(6, 5), Vector2i(7, 4), Vector2i(8, 3),
		Vector2i(9, 3), Vector2i(10, 3), Vector2i(11, 4), Vector2i(12, 4),
		Vector2i(13, 5), Vector2i(14, 6), Vector2i(15, 7), Vector2i(16, 7),
		Vector2i(17, 8),
	]
	for cell: Vector2i in boardwalk:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH)

	# Side path
	var side_walk: Array[Vector2i] = [
		Vector2i(5, 6), Vector2i(4, 5), Vector2i(4, 4), Vector2i(5, 3),
		Vector2i(6, 3), Vector2i(7, 4), Vector2i(8, 5), Vector2i(9, 5),
	]
	for cell: Vector2i in side_walk:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH_ALT)


static func _paint_castle(tilemap: TileMapLayer) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99

	# Fill with grey stone floor (castle courtyard)
	for col: int in range(GRID_COLS):
		for row: int in range(GRID_ROWS):
			var tile: Vector2i = CASTLE_FLOOR_L if rng.randi_range(0, 1) == 0 else CASTLE_FLOOR_R
			tilemap.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, tile)

	# Lighter courtyard center (dirt paths between stone)
	for col: int in range(2, GRID_COLS - 2):
		for row: int in range(2, GRID_ROWS - 4):
			var tile: Vector2i = DIRT_PLAIN if rng.randi_range(0, 2) > 0 else CASTLE_FLOOR_L
			tilemap.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, tile)

	# Castle walls (top)
	for col: int in range(GRID_COLS):
		tilemap.set_cell(Vector2i(col, 0), ATLAS_SOURCE_ID, CASTLE_BATTLEMENT)
	# Left wall
	for row: int in range(GRID_ROWS):
		tilemap.set_cell(Vector2i(0, row), ATLAS_SOURCE_ID, CASTLE_WALL)
	# Right wall
	for row: int in range(GRID_ROWS):
		tilemap.set_cell(Vector2i(GRID_COLS - 1, row), ATLAS_SOURCE_ID, CASTLE_WALL)

	# Moat area (bottom rows — darker stone)
	for col: int in range(GRID_COLS):
		for row: int in range(GRID_ROWS - 4, GRID_ROWS):
			tilemap.set_cell(Vector2i(col, row), ATLAS_SOURCE_ID, CASTLE_FLOOR_R)

	# Main path from gate to throne room
	var main_path: Array[Vector2i] = [
		Vector2i(10, 10), Vector2i(10, 9), Vector2i(10, 8),
		Vector2i(10, 7), Vector2i(9, 6), Vector2i(8, 5),
		Vector2i(7, 5), Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 2),
	]
	for cell: Vector2i in main_path:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH)

	# Side path
	var side_path: Array[Vector2i] = [
		Vector2i(8, 5), Vector2i(9, 5), Vector2i(10, 5),
		Vector2i(11, 5), Vector2i(12, 5), Vector2i(13, 6), Vector2i(14, 6),
	]
	for cell: Vector2i in side_path:
		tilemap.set_cell(cell, ATLAS_SOURCE_ID, DIRT_PATH_ALT)

	# Drawbridge
	for row: int in range(9, 12):
		tilemap.set_cell(Vector2i(9, row), ATLAS_SOURCE_ID, DIRT_PATH)
		tilemap.set_cell(Vector2i(10, row), ATLAS_SOURCE_ID, DIRT_PATH)
		tilemap.set_cell(Vector2i(11, row), ATLAS_SOURCE_ID, DIRT_PATH)


# --- Object painters (buildings, trees, decorations) ---

static func _paint_forest_objects(obj: TileMapLayer) -> void:
	# Houses representing folder directories (3 wide x 3 tall each)
	_paint_house_brown(obj, Vector2i(7, 5))         # Documents
	_paint_house_red(obj, Vector2i(12, 7))           # Pictures
	_paint_house_brown(obj, Vector2i(16, 9))         # Music
	_paint_house_stone(obj, Vector2i(21, 12))        # Quarantine

	# Large trees (scattered across expanded map)
	_paint_tree_large(obj, Vector2i(0, 0))
	_paint_tree_large(obj, Vector2i(0, 7))
	_paint_tree_large(obj, Vector2i(0, 14))
	_paint_tree_large(obj, Vector2i(13, 0))
	_paint_tree_large(obj, Vector2i(20, 0))
	_paint_tree_large(obj, Vector2i(27, 0))
	_paint_tree_large(obj, Vector2i(27, 6), true)
	_paint_tree_large(obj, Vector2i(27, 11))
	_paint_tree_large(obj, Vector2i(20, 15), true)
	_paint_tree_large(obj, Vector2i(10, 15))

	# Small decorative trees
	obj.set_cell(Vector2i(3, 5), ATLAS_SOURCE_ID, SMALL_TREE_GREEN)
	obj.set_cell(Vector2i(6, 12), ATLAS_SOURCE_ID, SMALL_TREE_AUTUMN)
	obj.set_cell(Vector2i(15, 5), ATLAS_SOURCE_ID, SMALL_TREE_GREEN)
	obj.set_cell(Vector2i(19, 8), ATLAS_SOURCE_ID, TALL_CONIFER)
	obj.set_cell(Vector2i(24, 6), ATLAS_SOURCE_ID, SMALL_TREE_GREEN)
	obj.set_cell(Vector2i(11, 14), ATLAS_SOURCE_ID, SMALL_TREE_AUTUMN)
	obj.set_cell(Vector2i(23, 16), ATLAS_SOURCE_ID, TALL_CONIFER)

	# Mushrooms
	obj.set_cell(Vector2i(4, 9), ATLAS_SOURCE_ID, MUSHROOM)
	obj.set_cell(Vector2i(14, 13), ATLAS_SOURCE_ID, MUSHROOM)
	obj.set_cell(Vector2i(22, 9), ATLAS_SOURCE_ID, MUSHROOM)

	# Signposts at gates (visual markers — NPC sprites handle the rest)
	obj.set_cell(Vector2i(2, 2), ATLAS_SOURCE_ID, SIGN_WOODEN)   # /var gate
	obj.set_cell(Vector2i(27, 2), ATLAS_SOURCE_ID, SIGN_WOODEN)  # /etc gate
	obj.set_cell(Vector2i(27, 16), ATLAS_SOURCE_ID, SIGN_WOODEN) # /tmp gate


static func _paint_swamp_objects(obj: TileMapLayer) -> void:
	# Structures
	_paint_house_brown(obj, Vector2i(6, 2))        # Log keeper's hut
	_paint_house_stone(obj, Vector2i(12, 3))       # Investigation post

	# Trees
	_paint_tree_large(obj, Vector2i(0, 0))
	_paint_tree_large(obj, Vector2i(0, 4))
	_paint_tree_large(obj, Vector2i(17, 0), true)
	_paint_tree_large(obj, Vector2i(16, 9), true)

	# Small trees and mushrooms
	obj.set_cell(Vector2i(5, 8), ATLAS_SOURCE_ID, SMALL_TREE_AUTUMN)
	obj.set_cell(Vector2i(11, 1), ATLAS_SOURCE_ID, SMALL_TREE_GREEN)
	obj.set_cell(Vector2i(3, 5), ATLAS_SOURCE_ID, MUSHROOM)
	obj.set_cell(Vector2i(13, 8), ATLAS_SOURCE_ID, MUSHROOM)

	# NPC/object markers
	obj.set_cell(Vector2i(5, 3), ATLAS_SOURCE_ID, SIGN_WOODEN)    # Swamp Guide
	obj.set_cell(Vector2i(10, 2), ATLAS_SOURCE_ID, CHEST)         # Guide Terminal
	obj.set_cell(Vector2i(15, 7), ATLAS_SOURCE_ID, TOOL_SHIELD)   # Boss

	# Gate signs
	obj.set_cell(Vector2i(1, 1), ATLAS_SOURCE_ID, SIGN_WOODEN)    # /home gate
	obj.set_cell(Vector2i(18, 1), ATLAS_SOURCE_ID, SIGN_WOODEN)   # /etc gate


static func _paint_castle_objects(obj: TileMapLayer) -> void:
	# Castle buildings
	_paint_house_stone(obj, Vector2i(3, 2))        # Throne room
	_paint_house_stone(obj, Vector2i(7, 2))        # Guard house
	_paint_house_brown(obj, Vector2i(12, 2))       # Archives

	# Castle wall towers (using battlement tiles)
	obj.set_cell(Vector2i(1, 1), ATLAS_SOURCE_ID, CASTLE_BATTLEMENT_2)
	obj.set_cell(Vector2i(18, 1), ATLAS_SOURCE_ID, CASTLE_BATTLEMENT_2)

	# Archway at gate
	obj.set_cell(Vector2i(9, 8), ATLAS_SOURCE_ID, CASTLE_ARCH_L)
	obj.set_cell(Vector2i(10, 8), ATLAS_SOURCE_ID, CASTLE_ARCH_M)
	obj.set_cell(Vector2i(11, 8), ATLAS_SOURCE_ID, CASTLE_ARCH_R)

	# NPC/object markers
	obj.set_cell(Vector2i(6, 3), ATLAS_SOURCE_ID, SIGN_WOODEN)    # Castle Steward
	obj.set_cell(Vector2i(10, 4), ATLAS_SOURCE_ID, CHEST)         # Guide Terminal
	obj.set_cell(Vector2i(13, 6), ATLAS_SOURCE_ID, TOOL_KEY)      # Creature
	obj.set_cell(Vector2i(4, 6), ATLAS_SOURCE_ID, TOOL_SHIELD)    # Boss

	# Decorations
	obj.set_cell(Vector2i(8, 4), ATLAS_SOURCE_ID, LAMP)
	obj.set_cell(Vector2i(14, 4), ATLAS_SOURCE_ID, LAMP)

	# Gate sign
	obj.set_cell(Vector2i(10, 10), ATLAS_SOURCE_ID, SIGN_WOODEN)
