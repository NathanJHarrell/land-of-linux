# Land of Linux — Game Design Document

## Overview

Land of Linux is an educational RPG that teaches Linux commands to families. The primary audience is children aged 4-7 playing with a parent. The game blends a soft roguelike structure with Runescape-style skill grinding, wrapped in a cozy storybook aesthetic.

The player is a wolf puppy drawn into a living computer world, where animal inhabitants need help solving system problems. Through exploration, quests, and encounters, players learn real Linux commands disguised as fantasy tools.

**Engine:** Godot 4 (GDScript) | **Platform:** Web browser (primary), native (future) | **Content:** JSON-driven modular system

---

## Core Design Pillars

1. **Engaging but chill** — No fail states, gentle nudges, Stardew Valley pacing
2. **Soft roguelike** — Random encounters and loot, no permadeath, every session feels fresh
3. **Runescape skill grinding** — Use-based leveling, visible progress, "one more level" dopamine
4. **Progressive reveal** — Fantasy names first, real Linux paths revealed as you level up
5. **Family-friendly** — Age modes (tap-based for young kids, typing for older), parent co-play
6. **Community modules** — JSON-driven content packs, community-extensible

---

## Skills System

### Architecture

- Each skill levels independently with **no cap**
- Players start with the skills introduced by their starting zone (Module 1)
- New skills unlock when discovering new world zones (future modules)
- XP sources: command usage (small), quest completion (medium), encounters (medium), milestones (large)
- Milestone levels (5, 10, 15, 25, 50, 75) unlock new commands, items, and cosmetics within that skill
- Beyond milestones, levels are uncapped — XP curve scales exponentially so early levels feel fast, high levels require dedication
- Prestige titles unlock at high-level thresholds (see Prestige Titles)
- Commands can also be quest-gated or rarity-gated

### XP Curve

XP required for level N: `base_xp * (N ^ exponent)`

Suggested starting values (tunable per skill):
- `base_xp`: 50
- `exponent`: 1.5

| Level | XP Required | Cumulative XP |
|-------|-------------|---------------|
| 1 | 0 (starting) | 0 |
| 2 | 50 | 50 |
| 5 | 559 | 1,208 |
| 10 | 1,581 | 8,133 |
| 25 | 6,250 | 74,561 |
| 50 | 17,678 | 400,818 |
| 99 | 49,253 | 2,177,747 |

Early levels are fast (a few encounters). High levels require dedication.

### Phase 1 Skills — Module 1: Home Forest (/home)

**Pathfinding** — Knowing where you are and moving around

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `pwd` | Compass |
| 5 | `cd` | Door — basic navigation |
| 15 | `cd ..` and `cd ~` | Shortcuts |
| 25 | `pushd` / `popd` | Breadcrumbs |

**Scouting** — Seeing what's around you

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `ls` | Binoculars |
| 5 | `ls -l` | Spyglass — detailed view |
| 15 | `ls -a` | Ghost Goggles — hidden files |
| 25 | `find` | Tracker — search by name |

**Construction** — Creating and copying things

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `touch` | Seed — create empty files |
| 5 | `mkdir` | Blueprint — create directories |
| 15 | `cp` | Mirror — copy files |
| 25 | `echo` | Voice — write text to files |

**Crafting** — Moving, removing, reshaping

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `mv` | Crate — move/rename |
| 5 | `rm` | Eraser — remove files (with safety prompts) |
| 15 | `rmdir` | Demolisher — remove empty dirs |
| 25 | `ln` | Thread — create links |

### Phase 2 Skills — Module 2: The Log Swamp (/var)

**Reading** — Understanding file contents

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `cat` | Scroll Reader |
| 5 | `head` / `tail` | Peek Top / Peek Bottom |
| 15 | `less` | Slow Reader — paginated view |
| 25 | `wc` | Counter — word/line counts |

**Investigation** — Searching within files

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `grep` | Magnifier — find text in files |
| 5 | `sort` | Organizer |
| 15 | `diff` | Comparer |
| 25 | `uniq` | Deduplicator |

### Phase 3 Skills — Module 3: Config Castle (/etc)

**Permissions** — Authority and access

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `chmod` | Key Ring — change permissions |
| 5 | `chown` | Deed — change ownership |
| 15 | `sudo` | Crown — elevated commands |
| 25 | `su` | Disguise — switch user |

**Plumbing** — Chaining commands

| Level | Unlock | Fantasy Name |
|-------|--------|-------------|
| 1 | `\|` pipe | Tunnel — chain output to input |
| 5 | `>` redirect | Funnel — output to file |
| 15 | `>>` append | Dropper — append to file |
| 25 | `tee` | Splitter — output to file AND screen |

### Future Phase Skills

**Scripting** (Module 4 — The Great City, /usr): bash variables, loops, if/else, functions

**Process Wrangling** (Module 5 — The Living Archive, /proc): ps, top, kill, bg/fg, jobs

**Networking** (Module 6 — The Harbor, /net concept): curl, wget, ssh, ping

**Package Management** (Module 7 — The Market, /opt): apt/dnf concepts, installing tools

---

## World Design

### Progressive Reveal System

Each zone has a **fantasy name** and a **real path**. Young players see the fantasy name. As skills level up, the real path is revealed alongside it.

| Fantasy Name | Real Path | Module | Skills Taught |
|-------------|-----------|--------|---------------|
| Home Folder Forest | /home/pup/ | 1 | Pathfinding, Scouting, Construction, Crafting |
| The Log Swamp | /var/log/ | 2 | Reading, Investigation |
| Config Castle | /etc/ | 3 | Permissions, Plumbing |
| Shifting Sands | /tmp/ | Future | Temp files, cleanup concepts |
| The Great City | /usr/ | Future | Scripting |
| The Workshop | /dev/ | Future | Devices concept |
| The Living Archive | /proc/ | Future | Processes |
| The Forbidden Tower | /root/ | Future | Endgame / root access |

### Zone Structure

Each zone contains:

- **Overworld area** — NPCs, hotspots, and wanderable space
- **Encounter pool** — Randomized encounters drawn from a zone-specific pool
- **Quest chain** — Story-driven sequence that teaches zone skills (8-12 quests per zone)
- **Boss encounter** — Gatekeeper to next zone or major reward
- **Mission board** — Repeatable tasks for XP grinding
- **Expedition areas** — Short run-based sequences for bonus loot (2-3 per zone)

---

## Encounter System (Soft Roguelike)

### Three Encounter Modes

**Wander & Discover** — Walk around the zone, stumble into random creature encounters. The world refreshes periodically with new creatures at different hotspots.

**Mission Board** — NPC-posted tasks with clear goals: "Help 3 creatures in the forest using `cd`", "Find the lost file in Documents using `ls`". Random encounters within the mission. XP rewards scale with difficulty.

**Expedition Runs** — Enter a sub-area, face 3-5 randomized encounters in sequence. Each encounter is a mini-puzzle. Complete the run for bonus loot. The sub-area's directory tree is procedurally generated each run. Can replay for better rewards.

### Encounter Design

- Each encounter has a **creature**, a **required skill/command**, and a **randomized directory tree**
- Success = XP + loot roll
- Failure = hint + retry (no punishment, no fail state)
- Loot tables per zone with rarity tiers
- Encounters are tagged by skill and difficulty tier for filtering

### Difficulty Scaling (Growth Stage)

Difficulty is tied to the player's **puppy growth stage** (total combined skill levels), not individual skill levels. The puppy's appearance *is* the difficulty level.

| Growth Stage | Total Levels | Directory Tree | Commands | Hints |
|-------------|-------------|----------------|----------|-------|
| Tiny Pup | 0-20 | Simple (2-3 folders) | Single command | Heavy — auto-shown |
| Young Pup | 21-60 | Moderate (4-5 folders) | Single command | Light — shown after pause |
| Brave Dog | 61-150 | Deeper (5-7 folders) | May combine 2 commands | On request only |
| Wise Dog | 151-300 | Complex (nested, hidden files) | Multi-command puzzles | Minimal |
| Elder Guide | 301-499 | Tricky (red herrings, symlinks) | Multi-skill encounters | Near-zero |
| Ascended Guide | 500-999 | Challenging (speed, multi-step chains) | Full command chains | None |
| Mythic Guardian | 1000+ | Extreme (everything at once) | Mastery-level puzzles | None |

- Players can replay lower-tier encounters for XP (diminishing returns)
- Expedition runs allow choosing a difficulty tier up to current growth stage — higher tier = better loot
- Growth stage determines loot table rarity weights (higher stage = higher chance of Rare+ drops)

### Random Boss Encounters (Roguelike Ambushes)

Inspired by true roguelike design — while wandering zones or running expeditions, the player can be **ambushed by a boss-tier creature** at random. This brings real tension to exploration without punishing failure.

**Two Boss Types:**

**Defeatable Bosses** — The player has the commands and skills needed to beat this one. A multi-step encounter using commands they've already unlocked. Success = rare loot, big XP, bragging rights on the leaderboard.

**Flee Bosses** — The player stumbles into something they're not ready for yet. The only correct answer is `flee` — a special command that always exists in the player's toolkit, usable any time. No shame, no penalty. The boss lumbers off. The world acknowledges the pup was wise to run.

**Design Notes:**
- `flee` is always available as a command option in any encounter UI (tap-to-build chip + typed input)
- Flee bosses are tuned to appear when the player lacks the skill tier to defeat them — creates a "come back when you're stronger" moment
- Defeating a boss that ambushed you gives a bonus loot roll (reward for being caught off-guard and winning anyway)
- Boss ambush frequency scales with zone depth and expedition difficulty tier
- Defeatable vs. flee determination is based on player's current available commands vs. boss's required command set
- Both boss types can become leaderboard entries: "Bosses Defeated" and "Bosses Outran" as separate stats

**Example:**
> *You're wandering the Log Swamp when the Bog Warden rises from the muck. You have `grep` and `sort` unlocked. The Bog Warden requires `diff` — which you haven't reached yet. Your only move: `flee`. The swamp remembers.*

---

## Loot & Reward System

### Command Tools

Every command has a corresponding tool item. The tool is what the player "uses" when executing a command.

| Command | Tool | Upgraded Variants |
|---------|------|-------------------|
| `pwd` | Compass | Gilded Compass, Astral Compass |
| `ls` | Binoculars | Spyglass, Ghost Goggles |
| `cd` | Door | Enchanted Door, Portal |
| `find` | Tracker | — |
| `touch` | Seed | Golden Seed, Ancient Seed |
| `mkdir` | Blueprint | Master Blueprint |
| `cp` | Mirror | Prismatic Mirror |
| `echo` | Voice | — |
| `mv` | Crate | Enchanted Crate |
| `rm` | Eraser | — |
| `rmdir` | Demolisher | — |
| `ln` | Thread | Silver Thread |
| `cat` | Scroll Reader | — |
| `grep` | Magnifier | Crystal Magnifier |
| `chmod` | Key Ring | Master Key Ring |
| `\|` pipe | Tunnel | — |
| `>` | Funnel | — |
| `>>` | Dropper | — |
| `tee` | Splitter | — |
| `head` | Peek Top | — |
| `tail` | Peek Bottom | — |
| `less` | Slow Reader | — |
| `wc` | Counter | — |
| `sort` | Organizer | — |
| `diff` | Comparer | — |
| `uniq` | Deduplicator | — |
| `chown` | Deed | — |
| `sudo` | Crown | — |
| `su` | Disguise | — |
| `pushd`/`popd` | Breadcrumbs | — |

### Rarity Tiers

**Common > Rare > Legendary > Mythic**

- **Common**: Unlocked by reaching the skill milestone
- **Rare**: Dropped from expedition runs and mission board rewards
- **Legendary**: Dropped from boss encounters and high-difficulty expeditions
- **Mythic**: Crafted at workshop using Legendary tool + boss tokens + rare materials

Higher rarity = better visual effects + helper hints during encounters (e.g., Legendary Compass highlights the answer path).

### Other Item Types

- **Materials** — Zone-specific crafting materials used for upgrades at the workshop
- **Tokens** — Boss drops required alongside materials for Legendary+ upgrades
- **Cosmetics** — Puppy accessories unlocked at milestones
- **Blueprints** — Recipes for crafting advanced items (future)

---

## Command Visual Identity

Commands are the core learning unit and must be instantly recognizable wherever they appear.

### Styling Rules

- **Monospace font** — Commands render in a distinct monospace/pixel font, contrasting with the storybook body font
- **Background pill** — Commands sit inside a rounded pill/badge with a tinted background and subtle border
- **Color coding by skill** — The pill's accent color matches the command's parent skill:
  - Pathfinding: **blue**
  - Scouting: **gold/amber**
  - Construction: **green**
  - Crafting: **orange**
  - Reading: **purple**
  - Investigation: **teal**
  - Permissions: **red**
  - Plumbing: **silver**
- **Icon prefix** — Each command's fantasy tool icon can optionally appear as a small inline icon before the text
- **Interactive** — In dialogue and quest text, command pills are tappable/hoverable to show a tooltip with description and fantasy name

### Implementation Approach

- Create a BBCode tag (e.g., `[cmd]ls[/cmd]`) that auto-applies pill styling
- Use Godot's `RichTextLabel` with BBCode where commands appear inline with other text
- ThemeManager defines the command font + skill color palette
- All content systems (dialogue, quests, encounters) use the tag consistently
- Consider a `CommandLabel` scene for reuse across UI contexts

---

## Age Mode System

### Player Setup

At character creation, parent selects mode:

- **Young Explorer** (4-7): Tap-to-build command interface, larger buttons, simpler text, more visual cues
- **Terminal Trainee** (8+): Typing-based input, full command text, detailed descriptions
- Can switch anytime from settings

### Tap-to-Build Interface (Young Explorer)

1. Tap a command icon (e.g., cd door icon)
2. Visual list of valid destinations appears (folder icons with names)
3. Tap destination
4. Command builds visually: `[cd] [Documents]`
5. Tap "Run!" to execute
6. The real command text is always shown so they learn the syntax passively

### Terminal Input (Terminal Trainee)

1. Command prompt appears with blinking cursor
2. Player types the full command
3. Tab completion available for paths
4. Typo-tolerant: near-miss suggestions shown ("Did you mean `cd Documents`?")
5. Command history with up-arrow recall

---

## Feedback & Progression Systems

### Immediate Feedback

- **Floating XP drops**: "+5 Pathfinding XP" floats up from the action
- **Command sparkle**: Successful command execution has a satisfying particle effect
- **Sound effects**: Distinct sounds for XP gain, level up, loot drop, quest complete
- **Screen shake**: Subtle shake on big moments (boss defeat, level-up)

### Level-Up Events

- Full-screen fanfare animation with skill name and new level
- "NEW UNLOCK!" callout if a milestone was reached
- Summary of what was unlocked (new command, new item, new cosmetic)

### Puppy Evolution

Growth stages tied to total combined skill levels:

| Total Levels | Stage | Visual |
|-------------|-------|--------|
| 0-20 | Tiny Pup | Small, round, big eyes |
| 21-60 | Young Pup | Slightly bigger, more confident |
| 61-150 | Brave Dog | Full-sized, adventurer gear |
| 151-300 | Wise Dog | Distinguished, slight glow |
| 301-499 | Elder Guide | Majestic, helps other pups |
| 500-999 | Ascended Guide | Ethereal glow, trailing particles |
| 1000+ | Mythic Guardian | Legendary aura, unique idle animations |

### Cosmetic Accessories (Skill Milestones)

| Skill | Level 25 Unlock |
|-------|----------------|
| Pathfinding | Explorer hat |
| Scouting | Magnifying glass collar charm |
| Construction | Tool belt |
| Crafting | Artisan bandana |
| Reading | Reading glasses |
| Investigation | Detective cap |
| Permissions | Key chain |
| Plumbing | Pipe wrench charm |

### Skill Capes

Inspired by Runescape skillcapes — each skill has a unique cape that upgrades as you level. Capes are color-coded to match the skill's command pill color.

| Skill Level | Cape Tier | Visual |
|------------|-----------|--------|
| 99 | Cape | Simple cape in the skill's color, small skill icon clasp |
| 499 | Trimmed Cape | Gold trim, subtle particle trail, animated icon clasp |
| 999 | Mythic Cape | Glowing, flowing animation, unique particle effects, legendary clasp |

- Each skill has its own distinct cape design (e.g., Pathfinding cape has a compass motif, Scouting has binoculars)
- Capes are visible on the puppy in the overworld and on the leaderboard
- Earning all Mythic Capes unlocks the **Omega Cape** — a unique all-skill cape with a shifting color effect

---

## Prestige & Titles

### Growth Stage Titles

Earned by reaching total level thresholds:

| Total Levels | Growth Stage | Title |
|-------------|-------------|-------|
| 0-20 | Tiny Pup | "Pup" |
| 21-60 | Young Pup | "Young Explorer" |
| 61-150 | Brave Dog | "Brave Adventurer" |
| 151-300 | Wise Dog | "Wise Wanderer" |
| 301-499 | Elder Guide | "Elder Guide" |
| 500-999 | Ascended Guide | "Ascended" |
| 1000+ | Mythic Guardian | "Mythic Guardian" |

### Per-Skill Titles

Earned by reaching level thresholds in a single skill:

| Level | Title | Example |
|-------|-------|---------|
| 25 | Apprentice | "Apprentice Pathfinder" |
| 50 | Journeyman | "Journeyman Scout" |
| 99 | Master | "Master Builder" |
| 499 | Legend | "Legendary Scout" |
| 999 | Mythic | "Mythic Crafter" |

### Play Style Titles

Based on relative skill distribution:

- Mostly navigation: "Explorer"
- Mostly construction: "Builder"
- Mostly investigation: "Detective"
- Balanced across all: "Well-Rounded"
- Shown on puppy's nameplate

### Achievement Titles

Earned by reaching milestones across multiple skills:

| Requirement | Title |
|------------|-------|
| All skills at 25+ | "Pup" |
| All skills at 50+ | "Houndling" |
| All skills at 99+ | "Beta Hound" |
| All skills at 499+ | "Alpha Hound" |
| All skills at 999+ | "Mythic Hound" |
| Every per-skill title + every achievement title + Mythic Guardian growth stage | **"Completionist Hound"** |
| Completionist Hound + secret challenges (TBD) | **"Omega Hound"** |

**Omega Hound** is the ultimate title. Requires everything plus hidden endgame challenges. Displayed with a unique golden nameplate and particle effect.

---

## Leaderboard & Online Services (Convex)

### Why Convex

- Real-time reactive database — leaderboard updates live as players gain XP
- Zero server management, TypeScript backend functions
- Built-in auth, scheduled functions, and file storage
- Generous free tier, suitable for indie/educational game
- Godot communicates via HTTP (Convex HTTP actions) or WebSocket for real-time

### Leaderboard Features

**Global Leaderboards:**

| Board | Ranks By |
|-------|----------|
| Total Level | Sum of all skill levels |
| Individual Skill | Highest level in each skill |
| Boss Kill Count | KC per boss, sortable by each boss |
| Titles Earned | Number of prestige + achievement titles |
| Completionist Race | Progress toward Completionist (% of titles earned) |

**Leaderboard Data Per Entry:**

- Player name (puppy name) + achievement badge (highest earned title badge)
- Puppy growth stage + cosmetic preview (cape visible)
- Total level
- Individual skill levels (expandable, OSRS hiscores style)
- Boss kill counts (KC per boss, sortable)
- Active title
- Last active timestamp

**Achievement Badges:**

Each achievement title earns a unique badge icon displayed next to the player's name. The highest earned badge is shown by default; all earned badges are visible on the player's profile. Completionist Hound and Omega Hound badges have animated/glowing effects.

**Privacy & Safety:**

- No chat, no direct messaging — leaderboard only
- Puppy names filtered for inappropriate content
- Optional — players can opt out entirely and play offline-only
- Parent-controlled toggle in settings

### Convex Schema

```
players
  - playerId: string (unique)
  - puppyName: string
  - puppyStage: string
  - activeTitle: string
  - skillLevels: { pathfinding: number, scouting: number, ... }
  - totalLevel: number
  - titlesEarned: string[]
  - bossKillCounts: { [bossId]: number }
  - activeCape: string | null
  - highestBadge: string
  - lastSync: timestamp

leaderboard_cache
  - board: string ("total" | "pathfinding" | "scouting" | "titles" | ...)
  - entries: top N cached for fast reads
  - updatedAt: timestamp
```

### Save & Sync Design

**Primary save is local** — stored on the player's device (browser localStorage/IndexedDB for web, user:// for native Godot). Server save is a cloud backup.

**Local save (always):**

- All game state (skills, inventory, quests, puppy cosmetics, settings) saved locally
- Game works fully offline — no internet required

**Cloud save (Convex, if online):**

- Full save data synced to Convex as cloud backup (~5-20KB per player)
- Allows players to log in from a different device and resume
- Sync happens on manual save — not continuous
- Conflict resolution: timestamp-based, most recent save wins (with prompt if diverged)

**Leaderboard snapshot (lightweight):**

- Separate ~1-2KB leaderboard record: puppy name, skill levels, total level, titles, active cape, boss kill counts, highest achievement badge
- Updated alongside cloud save, stored in dedicated leaderboard table for fast queries
- Leaderboard reads via real-time subscriptions (WebSocket) or polling (HTTP)

**Backup & portability:**

- Players can export/import saves as JSON files for manual backup or transfer
- Cloud save provides automatic backup for online players

---

## Module System (Community Content)

### Module Structure

Each module is a folder in `data/modules/` containing JSON files:

```
module_id/
  module.json        — metadata, required skills, zone info
  quests.json        — quest chains
  dialogue.json      — NPC dialogue trees
  world.json         — zone layout, hotspots, encounter pools
  encounters.json    — encounter definitions
  items.json         — items, loot tables
  creatures.json     — creature definitions
  skills.json        — skill definitions (if adding new skills)
  missions.json      — mission board tasks
  expeditions.json   — expedition run definitions
```

### Module Metadata Schema

```json
{
  "id": "home_forest",
  "name": "Home Folder Forest",
  "version": "2.0",
  "zone": {
    "fantasy_name": "Home Folder Forest",
    "real_path": "/home"
  },
  "required_modules": [],
  "skills_introduced": ["pathfinding", "scouting", "construction", "crafting"],
  "level_range": {
    "min": 1,
    "max": 30
  },
  "commands_introduced": ["pwd", "ls", "cd", "mv", "touch", "mkdir", "cp", "rm"]
}
```

### Skills Definition Schema (skills.json)

```json
{
  "skills": [
    {
      "id": "pathfinding",
      "name": "Pathfinding",
      "description": "Knowing where you are and moving around",
      "color": "#4A90D9",
      "icon": "compass",
      "milestones": [
        { "level": 1, "unlock_type": "command", "unlock_id": "pwd" },
        { "level": 5, "unlock_type": "command", "unlock_id": "cd" },
        { "level": 15, "unlock_type": "command", "unlock_id": "cd_shortcuts" },
        { "level": 25, "unlock_type": "command", "unlock_id": "pushd_popd" },
        { "level": 25, "unlock_type": "cosmetic", "unlock_id": "explorer_hat" },
        { "level": 99, "unlock_type": "cape", "unlock_id": "pathfinding_cape" },
        { "level": 499, "unlock_type": "cape", "unlock_id": "pathfinding_trimmed_cape" },
        { "level": 999, "unlock_type": "cape", "unlock_id": "pathfinding_mythic_cape" }
      ],
      "xp_curve": {
        "base_xp": 50,
        "exponent": 1.5
      }
    }
  ]
}
```

### Encounters Definition Schema (encounters.json)

```json
{
  "encounters": [
    {
      "id": "lost_squirrel_01",
      "creature": "squirrel",
      "creature_name": "Nutkin",
      "description": "A squirrel has lost track of their acorn stash!",
      "required_skill": "scouting",
      "required_command": "ls",
      "min_growth_stage": "tiny_pup",
      "directory_tree": {
        "type": "template",
        "base": "/home/pup",
        "folders": ["Documents", "Downloads", "Pictures"],
        "target_file": "acorn_stash.txt",
        "target_location": "Documents",
        "randomize_folders": true,
        "extra_folder_pool": ["Music", "Videos", "Projects"]
      },
      "success": {
        "xp": { "scouting": 15 },
        "loot_table": "forest_common",
        "dialogue": "encounter_squirrel_success"
      },
      "hints": [
        "Try looking around with your Binoculars!",
        "Use [cmd]ls[/cmd] to see what's in each folder.",
        "The acorns are in the Documents folder. Try [cmd]ls Documents[/cmd]!"
      ]
    }
  ]
}
```

### Quest Chain Schema (quests.json)

```json
{
  "quests": [
    {
      "id": "forest_intro_01",
      "title": "Where Am I?",
      "description": "You've just arrived in the Home Folder Forest. Find your bearings!",
      "chain": "forest_intro",
      "chain_index": 0,
      "objectives": [
        {
          "type": "use_command",
          "command": "pwd",
          "count": 1,
          "description": "Use your Compass to find out where you are"
        }
      ],
      "rewards": {
        "xp": { "pathfinding": 25 },
        "items": [{ "id": "compass", "rarity": "common" }]
      },
      "next_quest": "forest_intro_02",
      "dialogue_start": "quest_forest_intro_01_start",
      "dialogue_complete": "quest_forest_intro_01_complete"
    }
  ]
}
```

### Loot Table Schema (items.json)

```json
{
  "loot_tables": {
    "forest_common": {
      "rolls": 1,
      "entries": [
        { "item_id": "acorn_material", "weight": 50, "min_qty": 1, "max_qty": 3 },
        { "item_id": "compass_rare", "weight": 5, "rarity": "rare" },
        { "item_id": "nothing", "weight": 45 }
      ]
    }
  },
  "items": [
    {
      "id": "compass",
      "name": "Compass",
      "type": "tool",
      "command": "pwd",
      "rarity": "common",
      "description": "Shows you where you are in the world.",
      "skill": "pathfinding"
    },
    {
      "id": "acorn_material",
      "name": "Acorn",
      "type": "material",
      "zone": "home_forest",
      "description": "A shiny acorn from the Home Folder Forest."
    }
  ]
}
```

### Expedition Schema (expeditions.json)

```json
{
  "expeditions": [
    {
      "id": "deep_forest_run",
      "name": "Deep Forest Trail",
      "description": "A winding path through the deeper parts of the forest.",
      "min_growth_stage": "tiny_pup",
      "encounter_count": { "min": 3, "max": 5 },
      "encounter_pool": ["lost_squirrel_01", "fallen_tree_01", "hidden_path_01"],
      "directory_tree_config": {
        "depth": { "min": 2, "max": 4 },
        "breadth": { "min": 2, "max": 3 },
        "include_hidden": false
      },
      "completion_rewards": {
        "xp_multiplier": 1.5,
        "bonus_loot_table": "forest_expedition_bonus"
      }
    }
  ]
}
```

### Mission Board Schema (missions.json)

```json
{
  "missions": [
    {
      "id": "forest_patrol_cd",
      "title": "Forest Patrol",
      "description": "Help 3 creatures find their way using your Door.",
      "type": "repeatable",
      "required_command": "cd",
      "target_count": 3,
      "encounter_pool": ["lost_creature_cd_01", "lost_creature_cd_02"],
      "rewards": {
        "xp": { "pathfinding": 30 },
        "loot_table": "mission_forest_common"
      },
      "cooldown_minutes": 30
    }
  ]
}
```

### Creatures Schema (creatures.json)

```json
{
  "creatures": [
    {
      "id": "squirrel",
      "name": "Squirrel",
      "description": "A friendly forest squirrel who tends to misplace things.",
      "zone": "home_forest",
      "sprite": "creatures/squirrel",
      "dialogue_pool": ["squirrel_greeting_01", "squirrel_greeting_02"],
      "associated_skills": ["scouting", "pathfinding"]
    }
  ]
}
```

### World Layout Schema (world.json)

```json
{
  "zone": {
    "id": "home_forest",
    "fantasy_name": "Home Folder Forest",
    "real_path": "/home/pup",
    "reveal_at_skill_level": 10,
    "background": "backgrounds/home_forest",
    "music": "music/forest_theme"
  },
  "hotspots": [
    {
      "id": "forest_clearing",
      "name": "Forest Clearing",
      "position": { "x": 400, "y": 300 },
      "encounter_pool": ["lost_squirrel_01", "fallen_tree_01"],
      "refresh_minutes": 15
    }
  ],
  "npcs": [
    {
      "id": "elder_owl",
      "name": "Elder Owl",
      "position": { "x": 200, "y": 150 },
      "role": "quest_giver",
      "dialogue": "elder_owl_default",
      "quest_chain": "forest_intro"
    },
    {
      "id": "mission_board_squirrel",
      "name": "Taskmaster Chip",
      "position": { "x": 600, "y": 200 },
      "role": "mission_board",
      "dialogue": "chip_default"
    }
  ]
}
```

---

## Game State Architecture

### State Structure (conceptual)

```
GameState
  player:
    puppyName: string
    ageMode: "young_explorer" | "terminal_trainee"
    growthStage: string (computed from totalLevel)
    activeTitle: string
    activeCape: string | null
    cosmetics: string[]

  skills:
    [skillId]:
      level: int
      currentXp: int
      xpToNextLevel: int
      unlockedCommands: string[]
      unlockedCosmetics: string[]

  inventory:
    tools: { [toolId]: { rarity: string, count: int } }
    materials: { [materialId]: int }
    tokens: { [tokenId]: int }
    cosmetics: string[]
    blueprints: string[]

  quests:
    active: { [questId]: { objectives: [{ current: int, target: int }] } }
    completed: string[]

  missions:
    active: { [missionId]: { progress: int, target: int } }
    cooldowns: { [missionId]: timestamp }

  world:
    currentZone: string
    discoveredZones: string[]
    hotspotStates: { [hotspotId]: { lastRefresh: timestamp } }

  titles:
    earned: string[]
    active: string

  stats:
    totalCommandsUsed: int
    commandCounts: { [command]: int }
    bossKillCounts: { [bossId]: int }
    expeditionsCompleted: int
    totalPlayTime: int

  settings:
    ageMode: string
    musicVolume: float
    sfxVolume: float
    leaderboardOptIn: bool

  meta:
    saveVersion: string
    lastSaved: timestamp
    lastSynced: timestamp | null
```

### Computed Properties

- **totalLevel**: Sum of all skill levels
- **growthStage**: Derived from totalLevel thresholds
- **availableCommands**: Union of all unlocked commands across skills
- **earnedTitles**: Computed from skill levels, growth stage, and achievement checks

---

## Implementation Phases

### Phase 0: Vision Document (this document)

Write `docs/GAME_DESIGN.md` with all systems defined above.

### Phase 1: Core Systems Rewrite

- New GameState with skill XP, leveling, milestones
- XP curve calculation and level-up detection
- New encounter engine with randomized directory trees
- New loot table system with rarity rolls
- Age mode toggle + tap-to-build input
- XP drop / level-up feedback UI
- Command pill BBCode styling
- Module loader (read JSON, populate game systems)

### Phase 2: Module 1 — Home Folder Forest (expanded)

- Rewrite current content as Module 1 using new systems
- Expand to 8 commands (pwd, ls, cd, mv, touch, mkdir, cp, rm)
- 8-12 quest chain
- 6-10 encounter definitions
- 3-4 creature definitions
- Mission board NPC + 4-6 repeatable missions
- 2-3 expedition areas
- Zone boss encounter
- Puppy growth stages: Tiny Pup and Young Pup
- Loot tables: forest_common, forest_expedition, forest_boss

### Phase 3: Module 2 — The Log Swamp (/var)

- New zone with swamp biome
- Reading + Investigation skills (8 new commands)
- New creatures and boss
- 8-12 quest chain
- Mission board + expedition areas
- Puppy growth stage: Brave Dog

### Phase 4: Module 3 — Config Castle (/etc)

- New zone with castle biome
- Permissions + Plumbing skills (8 new commands)
- New creatures and boss
- 8-12 quest chain
- Mission board + expedition areas
- Puppy growth stage: Wise Dog

### Phase 5: Leaderboard & Online (Convex)

- Set up Convex project and schema
- Player registration and auth
- Local save → Convex sync on manual save
- Global leaderboard UI (total level, per-skill, titles, boss KC)
- Completionist race board
- Achievement badge display
- Parent privacy toggle (opt-out)

### Phase 6+: Community & Polish

- Module creation guide / documentation
- Module validation tool (JSON schema validation)
- Workshop / crafting system for Mythic items
- Mastery challenges system
- Additional modules (Shifting Sands, The Great City, etc.)
- Sound design and music
- Accessibility features

---

## Reuse Assessment

### Keep from Current Codebase

- **UI/Theme layer**: Storybook theme, responsive panels, animations — all reusable
- **ThemeManager**: Extend with command pill colors and skill color palette
- **Module loading infrastructure**: Adapt existing JSON loading for new schemas
- **Scene structure**: Main scene, panel layout, HUD positioning

### Rewrite

- **GameState**: Complete rewrite for skills, XP, inventory, growth stages
- **Encounter system**: New engine with randomized directory trees and difficulty scaling
- **Quest system**: New system supporting quest chains, objectives, and mission boards
- **Command system**: New system with skill gating, tool items, and rarity
- **Content data**: All JSON files rewritten to new schemas

### New Systems

- Loot table roller
- XP curve calculator
- Growth stage evaluator
- Title/achievement checker
- Expedition run manager
- Tap-to-build command builder (Young Explorer mode)
- Command pill BBCode effect
- Save/load with export/import
- Leaderboard client (Phase 5)
