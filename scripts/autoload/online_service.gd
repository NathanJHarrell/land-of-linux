extends Node

## OnlineService — client-side interface for the Convex backend (Phase 5).
##
## All HTTP calls are stubbed with TODO comments. The full interface is built
## so that once the Convex backend exists, only the HTTP bodies need filling in.

# ── Signals ──────────────────────────────────────────────────────────────────
signal sync_completed(success: bool)
signal leaderboard_updated(board_data: Array)
signal auth_completed(success: bool)

# ── Configuration ────────────────────────────────────────────────────────────

## Base URL for the Convex HTTP API. Set this before making any calls.
var api_url: String = "https://accomplished-bird-15.convex.site"

## Whether the player has opted in to online features.
var is_online: bool = false

## Player identifier returned by the backend after login.
var player_id: String = ""

## True while an HTTP request is in flight.
var is_syncing: bool = false

# ── Internals ────────────────────────────────────────────────────────────────

var _http_request: HTTPRequest = null

## Tracks what kind of request is in flight so the completion handler knows
## how to route the response.
var _pending_action: String = ""


# ══════════════════════════════════════════════════════════════════════════════
#  LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	_http_request = HTTPRequest.new()
	_http_request.name = "HTTPRequest"
	add_child(_http_request)
	_http_request.request_completed.connect(_on_request_completed)

	# Restore opt-in state from GameState settings
	is_online = bool(GameState.get_setting("leaderboard_opt_in", false))


# ══════════════════════════════════════════════════════════════════════════════
#  PUBLIC API
# ══════════════════════════════════════════════════════════════════════════════

## Toggle online features on or off (parent privacy control).
func set_online_enabled(enabled: bool) -> void:
	is_online = enabled
	GameState.set_setting("leaderboard_opt_in", enabled)
	if not enabled:
		player_id = ""


## Stub auth flow — would POST player_name to backend and receive a player_id.
func login(player_name: String) -> void:
	if not is_online:
		auth_completed.emit(false)
		return

	if api_url.is_empty():
		push_warning("OnlineService: api_url is not configured.")
		auth_completed.emit(false)
		return

	# Real HTTP call to Convex backend
	_pending_action = "login"
	var body: String = JSON.stringify({"player_name": player_name})
	var err := _http_request.request(api_url + "/auth/login", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		push_warning("OnlineService: login request failed to send (err=%d), falling back to stub." % err)
		_pending_action = ""
		# ── Stub fallback: simulate successful login ─────────────────────
		player_id = "stub_%s_%d" % [player_name.to_lower().replace(" ", "_"), randi()]
		print("[OnlineService] Stub login for '%s' -> player_id: %s" % [player_name, player_id])
		auth_completed.emit(true)


## Extract a leaderboard snapshot from GameState and sync it to the server.
func sync_save() -> void:
	if not is_online:
		sync_completed.emit(false)
		return

	if is_syncing:
		push_warning("OnlineService: sync already in progress.")
		return

	if player_id.is_empty():
		push_warning("OnlineService: not logged in.")
		sync_completed.emit(false)
		return

	var snapshot: Dictionary = _extract_leaderboard_snapshot()

	# Real HTTP call to Convex backend
	_pending_action = "sync"
	is_syncing = true
	var body: String = JSON.stringify({"player_id": player_id, "snapshot": snapshot})
	var err := _http_request.request(api_url + "/leaderboard/sync", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		push_warning("OnlineService: sync request failed to send (err=%d), falling back to stub." % err)
		_pending_action = ""
		# ── Stub fallback: simulate successful sync ──────────────────────
		print("[OnlineService] Stub sync — snapshot: ", snapshot)
		var timer: SceneTreeTimer = get_tree().create_timer(0.3)
		timer.timeout.connect(func() -> void:
			is_syncing = false
			sync_completed.emit(true)
		)


## Fetch leaderboard data from the server.
## board_type: "total", "pathfinding", "scouting", "construction", "crafting",
##             "reading", "investigation", "permissions", "plumbing"
func fetch_leaderboard(board_type: String) -> void:
	if not is_online:
		# Fall back to mock data when offline or not opted in
		leaderboard_updated.emit(_generate_mock_leaderboard(board_type))
		return

	if api_url.is_empty():
		leaderboard_updated.emit(_generate_mock_leaderboard(board_type))
		return

	# Real HTTP call to Convex backend
	_pending_action = "fetch_leaderboard"
	var fetch_url: String = api_url + "/leaderboard/fetch?board_type=" + board_type
	if not player_id.is_empty():
		fetch_url += "&player_id=" + player_id
	var err := _http_request.request(fetch_url, PackedStringArray([]), HTTPClient.METHOD_GET)
	if err != OK:
		push_warning("OnlineService: fetch_leaderboard request failed to send (err=%d), falling back to mock." % err)
		_pending_action = ""
		# ── Stub fallback: return mock data ──────────────────────────────
		print("[OnlineService] Stub fetch_leaderboard for board_type: %s" % board_type)
		leaderboard_updated.emit(_generate_mock_leaderboard(board_type))


# ══════════════════════════════════════════════════════════════════════════════
#  SNAPSHOT BUILDER
# ══════════════════════════════════════════════════════════════════════════════

## Build a lightweight snapshot of the current player's leaderboard-relevant data.
func _extract_leaderboard_snapshot() -> Dictionary:
	var skill_levels: Dictionary = {}
	for sid in GameState.SKILL_IDS:
		skill_levels[sid] = GameState.get_skill_level(sid)

	var boss_kills: Dictionary = {}
	var stats: Dictionary = GameState.profile.get("stats", {})
	var kill_counts: Dictionary = stats.get("boss_kill_counts", {})
	for boss_id in kill_counts:
		boss_kills[boss_id] = int(kill_counts[boss_id])

	var snapshot: Dictionary = {
		"puppy_name": str(GameState.profile.get("player_name", "Pup")),
		"skill_levels": skill_levels,
		"total_level": GameState.get_total_level(),
		"growth_stage": GameState.get_growth_stage(),
		"titles": GameState.get_earned_titles(),
		"active_title": GameState.get_active_title(),
		"boss_kills": boss_kills,
	}
	return snapshot


# ══════════════════════════════════════════════════════════════════════════════
#  MOCK DATA
# ══════════════════════════════════════════════════════════════════════════════

## Generate fake leaderboard entries for UI testing without a server.
func _generate_mock_leaderboard(board_type: String = "total") -> Array:
	var mock_names: Array[String] = [
		"Commander Biscuit", "Pixel Paws", "Sudo Snoot", "Kernel Pupper",
		"Byte Bark", "Shell Scout", "Grep Hound", "Patch Puppy",
		"Root Rover", "Pipe Pup",
	]
	var mock_stages: Array[String] = [
		"mythic_guardian", "ascended_guide", "elder_guide", "wise_dog",
		"brave_dog", "brave_dog", "young_pup", "young_pup",
		"tiny_pup", "tiny_pup",
	]
	var mock_titles: Array[String] = [
		"Mythic Guardian", "Ascended", "Elder Guide", "Wise Wanderer",
		"Brave Adventurer", "Master Scout", "Young Explorer", "Apprentice Builder",
		"Pup", "Pup",
	]
	var mock_total_levels: Array[int] = [
		1200, 680, 420, 210, 95, 78, 42, 30, 12, 6,
	]

	# Per-skill mock values (descending, roughly proportional to total)
	var mock_skill_values: Array[int] = [
		300, 170, 105, 53, 24, 20, 11, 8, 3, 2,
	]

	var entries: Array = []
	for i in range(mock_names.size()):
		var value: int = 0
		if board_type == "total":
			value = mock_total_levels[i]
		else:
			value = mock_skill_values[i]

		var entry: Dictionary = {
			"rank": i + 1,
			"puppy_name": mock_names[i],
			"growth_stage": mock_stages[i],
			"active_title": mock_titles[i],
			"value": value,
			"player_id": "mock_%d" % i,
		}
		entries.append(entry)

	# Inject the current player somewhere in the middle if online
	var player_entry: Dictionary = {
		"rank": 5,
		"puppy_name": str(GameState.profile.get("player_name", "Pup")),
		"growth_stage": GameState.get_growth_stage(),
		"active_title": GameState.get_active_title(),
		"value": GameState.get_total_level() if board_type == "total" else GameState.get_skill_level(board_type) if board_type in GameState.SKILL_IDS else GameState.get_total_level(),
		"player_id": player_id if not player_id.is_empty() else "local_player",
		"is_current_player": true,
	}

	# Insert player at rank 5 and shift others down
	entries.insert(4, player_entry)
	# Re-rank
	for i in range(entries.size()):
		entries[i]["rank"] = i + 1

	return entries


# ══════════════════════════════════════════════════════════════════════════════
#  HTTP HANDLING (placeholder)
# ══════════════════════════════════════════════════════════════════════════════

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	is_syncing = false

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("OnlineService: HTTP request failed (result=%d, code=%d)" % [result, response_code])
		_handle_error()
		return

	var json := JSON.new()
	var parse_error := json.parse(body.get_string_from_utf8())
	if parse_error != OK:
		push_warning("OnlineService: Failed to parse response JSON.")
		_handle_error()
		return

	var data: Variant = json.data

	match _pending_action:
		"login":
			player_id = str(data.player_id)
			print("[OnlineService] Logged in — player_id: %s" % player_id)
			auth_completed.emit(true)
		"sync":
			print("[OnlineService] Sync completed successfully.")
			sync_completed.emit(true)
		"fetch_leaderboard":
			var entries: Array = []
			if data is Dictionary and data.has("entries"):
				for raw_entry in data.entries:
					# Server returns camelCase; normalize to snake_case for game UI
					var entry: Dictionary = {
						"rank": int(raw_entry.get("rank", 0)),
						"puppy_name": str(raw_entry.get("puppyName", raw_entry.get("puppy_name", ""))),
						"growth_stage": str(raw_entry.get("growthStage", raw_entry.get("growth_stage", ""))),
						"active_title": str(raw_entry.get("activeTitle", raw_entry.get("active_title", ""))),
						"value": int(raw_entry.get("value", 0)),
						"player_id": str(raw_entry.get("playerId", raw_entry.get("player_id", ""))),
						"is_current_player": bool(raw_entry.get("isCurrentPlayer", false)),
					}
					entries.append(entry)
			leaderboard_updated.emit(entries)
		_:
			push_warning("OnlineService: Unknown pending action '%s'" % _pending_action)

	_pending_action = ""


func _handle_error() -> void:
	match _pending_action:
		"login":
			auth_completed.emit(false)
		"sync":
			sync_completed.emit(false)
		"fetch_leaderboard":
			leaderboard_updated.emit([])
	_pending_action = ""
