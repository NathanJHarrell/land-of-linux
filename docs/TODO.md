# Land of Linux Todo

## Archive (Vertical Slice — Complete)
- [x] Quest states for `The Lost Files`
- [x] Gate dialogue, creature events, boss/workshop access by quest state
- [x] Quest completion messaging and save checkpoints
- [x] Command Workshop panel
- [x] Purple Modules and boss tokens for rarity upgrades
- [x] Helper effects for `pwd`, `ls`, `cd`, `mv`
- [x] Command rarity presentation in inventory and workshop UI
- [x] UI overhaul — storybook theme, responsive panels, animations

---

## Phase 1: Core Systems Rewrite — COMPLETE

### Game State
- [x] Design new GameState resource/autoload (skills, inventory, quests, titles, stats)
- [x] Implement skill XP curve calculator (`base_xp * N^exponent`)
- [x] Implement level-up detection and milestone unlock system
- [x] Implement growth stage evaluator (total level -> puppy stage)
- [x] Implement title/achievement checker (per-skill, growth, achievement, play style)
- [x] Implement computed properties (totalLevel, availableCommands, earnedTitles)
- [x] Local save/load system (browser localStorage/IndexedDB for web, user:// for native)
- [x] Save export/import as JSON

### Encounter Engine
- [x] Randomized directory tree generator (depth, breadth, hidden files, red herrings)
- [x] Encounter runner — loads encounter definition, generates tree, validates player commands
- [x] Difficulty scaling by growth stage (tree complexity, hint level)
- [x] Hint system — staged hints with growth-stage-aware auto-show behavior
- [x] Success handler — XP award, loot roll, feedback triggers

### Loot System
- [x] Loot table roller (weighted random with rarity tiers)
- [x] Inventory management (tools, materials, tokens, cosmetics)
- [x] Rarity system for command tools (Common -> Rare -> Legendary -> Mythic)

### Age Mode
- [x] Age mode toggle in settings (Young Explorer / Terminal Trainee)
- [x] Tap-to-build command builder UI (Young Explorer)
- [x] Typing input with tab completion and typo tolerance (Terminal Trainee)
- [x] Command text always visible in both modes

### Feedback UI
- [x] Floating XP drop labels ("+5 Pathfinding XP")
- [x] Level-up fanfare animation (full-screen, skill name, new level)
- [x] "NEW UNLOCK!" callout at milestones with unlock summary
- [ ] Command sparkle particle effect on success
- [ ] Sound effect hooks (XP gain, level up, loot drop, quest complete)

### Command Visual Identity
- [x] `[cmd]` BBCode tag for RichTextLabel — monospace pill with skill color
- [x] Skill color palette in ThemeManager (blue, gold, green, orange, purple, teal, red, silver)
- [x] Tooltip on command pill hover/tap (description + fantasy name)

### Module Loader
- [x] Module loader — reads module folder, populates skills/encounters/quests/items/world
- [x] Module registry (track loaded modules, resolve dependencies)
- [ ] JSON schema validation for all module files

### UI Updates
- [x] Skills panel — new skill IDs, XP bars, growth stages, titles tab
- [x] Inventory panel — tools by skill with rarity, materials, tokens, cosmetics
- [x] Quest panel — quest chains with per-objective progress bars
- [x] Command workshop — mythic tier, fantasy names, skill colors
- [x] World scene wiring — all new systems connected, XP/loot on events

### Integration Verification
- [x] Cross-file signal/method consistency check
- [x] Autoload order verified
- [x] FeedbackManager loot key mismatch fixed

---

## Phase 2: Module 1 — Home Folder Forest (Expanded)

### Content Authoring — COMPLETE
- [x] Write `skills.json` — Pathfinding, Scouting, Construction, Crafting definitions
- [x] Write `encounters.json` — 10 encounter definitions across 4 skills
- [x] Write `creatures.json` — 6 creature definitions
- [x] Write `quests.json` — 10-quest chain (forest_intro series)
- [x] Write `missions.json` — 6 repeatable mission board tasks
- [x] Write `expeditions.json` — 3 expedition run definitions
- [x] Write `items.json` — 22 items, 4 loot tables
- [x] Write `dialogue.json` — NPC dialogue trees for quest givers, mission board, creatures
- [x] Write `world.json` — zone layout, 5 hotspots, 2 NPCs
- [x] Write `module.json` — metadata for Home Folder Forest module
- [x] 8 commands in LinuxSim: pwd, ls, cd, mv, touch, mkdir, cp, rm

### Systems Integration — COMPLETE
- [x] World scene wired to new module and systems
- [x] Quest chain playable start to finish (QuestChainManager + command tracking)
- [x] Mission board NPC functional with repeatable tasks (MissionTracker + MissionBoardPanel)
- [x] Expedition runs playable with procedural trees (ExpeditionRunner + ExpeditionPanel + SelectPanel)
- [x] Wander & Discover encounters at hotspots with refresh timer (HotspotManager + WanderEncounterPanel)
- [x] Puppy growth: Tiny Pup -> Young Pup progression visible (growth stage in HUD + skills panel)
- [x] Cosmetic unlocks at skill level 25 (via milestone system in GameState)

### Polish
- [ ] Tune XP values so Tiny Pup -> Young Pup feels achievable in ~2-3 sessions
- [ ] Tune loot drop rates for satisfying but not overwhelming rewards
- [ ] Playtest quest chain for clarity and age-appropriateness
- [ ] Verify both age modes work for all 8 commands
- [ ] Asset integration — wire extracted asset packs into scenes

---

## Phase 3: Module 2 — The Log Swamp (/var) — COMPLETE

- [x] Reading skill — cat, head/tail, less, wc (LinuxSim Phase 2 commands)
- [x] Investigation skill — grep, sort, diff, uniq (LinuxSim Phase 2 commands)
- [x] 10-quest chain (log_swamp module)
- [x] 6 new creatures and boss (Bog Warden)
- [x] Mission board (6 missions) + 3 expedition areas
- [x] Module content: 10 JSON files in data/modules/log_swamp/
- [x] Zone scene + script (log_swamp.tscn / log_swamp.gd)
- [ ] Puppy growth stage: Brave Dog

---

## Phase 4: Module 3 — Config Castle (/etc) — COMPLETE

- [x] Permissions skill — chmod, chown, sudo, su (LinuxSim Phase 3 commands)
- [x] Plumbing skill — pipe, redirect, append, tee (LinuxSim Phase 3 commands)
- [x] 10-quest chain (config_castle module)
- [x] 6 new creatures and boss (Stone Gargoyle King)
- [x] Mission board (6 missions) + 3 expedition areas
- [x] Module content: 10 JSON files in data/modules/config_castle/
- [x] Zone scene + script (config_castle.tscn / config_castle.gd)
- [ ] Puppy growth stage: Wise Dog

---

## Phase 5: Leaderboard & Online (Convex)

### Client-Side — COMPLETE
- [x] OnlineService autoload (auth, sync, fetch stubs with mock data)
- [x] Leaderboard snapshot extraction from GameState
- [x] LeaderboardPanel UI — 9 skill tabs, ranked player list, current player highlight
- [x] SettingsPanel UI — age mode, online toggle, puppy name, save export/import
- [x] Parent privacy toggle (opt-out of leaderboard)
- [x] Mock leaderboard data for offline testing

### Server-Side — COMPLETE
- [x] Set up Convex project (accomplished-bird-15)
- [x] Define Convex schema (players, leaderboard_cache with indexes)
- [x] Player registration and auth flow (POST /auth/login)
- [x] Cloud save sync endpoint (POST /leaderboard/sync)
- [x] Leaderboard query endpoints (GET /leaderboard/fetch?board_type=)
- [x] HTTP actions with CORS support
- [x] Leaderboard cache rebuild on sync
- [ ] Conflict resolution (timestamp-based with divergence prompt)
- [ ] Completionist race board
- [ ] Achievement badge display
- [ ] Puppy name content filter

---

## Phase 6+: Community & Polish

### Roguelike Boss Ambushes
- [ ] Random boss encounter trigger system (zone wander + expedition depth)
- [ ] `flee` command — always available, works in any encounter, no penalty
- [ ] Defeatable vs. flee boss classification (based on player's unlocked commands vs. boss required set)
- [ ] Boss ambush loot bonus (extra roll for defeating an ambush boss)
- [ ] Leaderboard stats: "Bosses Defeated" and "Bosses Outran"
- [ ] Boss ambush frequency tuning by zone depth and expedition tier

- [x] Module validation CLI tool (`godot4 --headless --script res://scripts/tools/validate_modules.gd`)
- [x] Progressive reveal system (fantasy name -> real path transition by growth stage)
- [ ] Module creation guide / documentation
- [ ] Workshop / crafting system for Mythic items
- [ ] Skill capes (99, 499, 999) and Omega Cape
- [ ] Additional zones: Shifting Sands (/tmp), The Great City (/usr), etc.
- [ ] Sound design and music
- [ ] Accessibility features
- [ ] Asset integration — wire extracted asset packs into scenes
