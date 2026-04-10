# Land of Linux Vertical Slice Technical Design

## Purpose
Define the first implementation target for `Land of Linux` and the supporting project structure needed to build it in Godot.

This document narrows the broader project plan into a concrete vertical slice that can be built, tested, and iterated on before full content production begins.

## Vertical Slice Goal
Deliver a browser-safe playable slice that proves the core game loop:
- create a player profile
- enter `/home/<user>`
- meet `Wise Old Bob`
- interact with a guided terminal surface
- resolve a repeatable misplaced-creature event
- preview the first recurring boss loop
- save and reload local progress
- load content from a data-driven module

## Non-Goals For This Slice
The following are intentionally out of scope for the initial scaffold and first implementation pass:
- full pixel art asset production
- full story scripting beyond the intro beats
- final combat balance
- full crafting economy implementation
- cloud saves
- community module packaging UX
- final browser optimization work
- final voice integration pipeline

## Engine And Runtime
- Engine target: `Godot 4`
- Language: `GDScript`
- Export target for the slice: `Web`
- Save location: `user://save_1.json`
- Content source: `res://data/modules/core_v1/*.json`

## System Architecture
The slice is organized into four layers.

### 1. App Layer
Responsible for scene switching and high-level flow.

Primary scene:
- `res://scenes/app/app_root.tscn`

Responsibilities:
- boot the game
- load modules
- route between menu, setup, and world scenes
- hold the current screen instance

### 2. Autoload Layer
Persistent singletons available across scenes.

Autoloads:
- `GameState`
- `ModuleRegistry`
- `SaveSystem`

Responsibilities:
- `GameState`: current profile, unlocked commands, currencies, quest flags, and lightweight progression helpers
- `ModuleRegistry`: load and expose content-only module data
- `SaveSystem`: serialize and deserialize local save data

### 3. Scene Layer
UI and world scenes that make up the actual vertical slice.

Planned scenes:
- `scenes/ui/main_menu.tscn`
- `scenes/ui/player_setup.tscn`
- `scenes/world/home_folder_forest.tscn`
- `scenes/ui/parent_helper_panel.tscn`
- `scenes/ui/guide_terminal.tscn`
- `scenes/ui/event_micro_terminal.tscn`
- `scenes/encounters/old_tanglestack_panel.tscn`

### 4. Content Data Layer
JSON files that describe the initial module.

Planned content files:
- `module.json`
- `commands.json`
- `quests.json`
- `dialogue.json`
- `bosses.json`
- `items.json`
- `world.json`

## Folder Layout
```text
assets/
  ui/
data/
  modules/
    core_v1/
docs/
scenes/
  app/
  encounters/
  ui/
  world/
scripts/
  app/
  autoload/
  encounters/
  ui/
  world/
```

## User Flow
The slice should follow this flow.

1. Launch into `Main Menu`
2. Start a new profile or continue an existing local save
3. Enter `Player Setup`
4. Choose name, presentation, and fur color
5. Save profile and enter `Home Folder Forest`
6. See current path based on the chosen name, such as `/home/luna`
7. Talk to `Wise Old Bob`
8. Open a `Guide Terminal`
9. Trigger a `Misplaced Creature Event`
10. Open an `Event Micro-Terminal`
11. Resolve the event through icon-first command use or typed command input
12. Preview `Old Tanglestack`
13. Save progress and return later through local save

## Scene Responsibilities
### App Root
Node type:
- `Control`

Responsibilities:
- preload high-level scenes
- swap the active screen in a single container
- connect scene signals for flow control
- request module reload at startup

### Main Menu
Node type:
- `Control`

Responsibilities:
- present title and vertical slice summary
- expose `Start New Game` and `Continue`
- disable `Continue` when no save exists

Signals:
- `start_requested`
- `continue_requested`

### Player Setup
Node type:
- `Control`

Responsibilities:
- capture player name
- capture presentation selection
- capture fur color
- preview resulting Linux home path
- create and save a new profile through `GameState`

Signals:
- `back_requested`
- `setup_complete`

### Home Folder Forest
Node type:
- `Control`

Responsibilities:
- present region title and current path
- show quest summary for `The Lost Files`
- toggle `Parent Helper`
- provide buttons for Bob, Guide Terminal, event encounter, and boss preview
- show locked paths to future regions
- expose a save button

Signals:
- `return_to_menu_requested`

### Parent Helper Panel
Node type:
- `PanelContainer`

Responsibilities:
- surface parent-facing narration cues
- list currently unlocked commands
- summarize what the child can do next

### Guide Terminal
Node type:
- `Control`

Responsibilities:
- show unlocked commands as child-facing buttons
- accept optional typed input for parents or older children
- provide gentle response text
- preview terminal style interaction

Signals:
- `closed`

### Event Micro-Terminal
Node type:
- `Control`

Responsibilities:
- load a random misplaced-creature event from module data
- present icon-first command options limited to learned commands
- allow typed command input using learned commands only
- award a `Purple Module` on a configurable random drop
- raise lightweight placeholder progression values for the slice

Signals:
- `closed`

### Old Tanglestack Panel
Node type:
- `Control`

Responsibilities:
- present boss personality and reward framing
- block resolution until `mv` is learned
- award one boss token per successful test clear in the scaffold
- demonstrate the repeatable boss loop structure

Signals:
- `closed`

## Module Data Model
The first module is `core_v1`.

### Module Manifest
Required keys:
- `id`
- `name`
- `version`
- `entry_region`
- `content`

`content` maps semantic content names to resource paths.

### Commands Data
Each command entry should define:
- `id`
- `display_name`
- `linux_name`
- `syntax`
- `skill`
- `default_rarity`
- `icon_key`
- `description`

### Quest Data
The first quest file should define `The Lost Files` with:
- title
- summary
- steps
- parent helper cues

### Dialogue Data
Dialogue is line-based and keyed by content id.

Fields:
- `speaker`
- `text`
- `voice_hint`
- `context`

### Boss Data
Boss definitions should include:
- `id`
- `name`
- `personality`
- `problem`
- `required_command`
- `token_item_id`

### World Data
World data should include:
- region metadata
- teaser paths
- misplaced-creature event definitions

## Save Data Shape
Initial save data is intentionally simple.

```json
{
  "player_name": "Pup",
  "linux_username": "pup",
  "presentation": "other",
  "fur_color": "gold",
  "current_region": "home_folder_forest",
  "last_checkpoint": "home_folder_forest_spawn",
  "unlocked_commands": ["pwd"],
  "command_rarities": {
    "pwd": "common"
  },
  "skills": {
    "Paths": 1,
    "Sorting": 1,
    "Moving": 1,
    "Crafting": 1
  },
  "currencies": {
    "purple_modules": 0
  },
  "boss_tokens": {
    "old_tanglestack": 0
  },
  "quest_flags": {
    "met_wise_old_bob": false
  }
}
```

## Progression Rules For The Slice
The scaffold needs a stable but lightweight placeholder progression path.

Recommended temporary unlock flow:
1. New profile starts with `pwd`
2. First conversation with `Wise Old Bob` unlocks `ls`
3. First successful misplaced-creature event unlocks `cd`
4. First visit to the `Guide Terminal` after learning `cd` unlocks `mv`
5. `Old Tanglestack` becomes test-clearable once `mv` is unlocked

This is not final design. It is an implementation convenience for the first playable slice.

## UI Rules
- child-facing actions must be large and obvious
- parent information must be separated from core child play surfaces
- terminal interactions must allow both icon-first and typed input
- all placeholder copy should assume a warm, calm, storybook tone

## Browser Constraints
- no runtime Python dependency
- no native extensions
- no arbitrary code mods
- save system limited to local browser storage through Godot's `user://` path abstraction
- content modules should remain static data files packaged with the build for now

## Implementation Notes
### Module Loading
`ModuleRegistry` should:
- scan `res://data/modules`
- look for `module.json`
- parse content paths
- expose helper methods to retrieve loaded content

### Save System
`SaveSystem` should:
- save the whole profile dictionary as JSON
- load the whole profile dictionary as JSON
- return safe defaults on missing or malformed data

### Game State
`GameState` should:
- own the canonical profile dictionary
- expose helpers for command unlocks, flags, boss tokens, and materials
- keep default values centralized
- emit signals when profile state changes

### Placeholder Progression
For the scaffold only:
- skill progression can be a direct level bump instead of full XP math
- boss clears can award a token immediately
- purple module drops can use the requested `1/25` chance
- rarity upgrades can be deferred until the workshop phase

## Risks
- manual scene scaffolding without an installed Godot editor may require cleanup once the project is first opened in the editor
- JSON data structures may evolve as quest scripting becomes more detailed
- browser export constraints may require additional UI and asset size discipline once art and audio are added

## Done Criteria For This Step
This step is complete when the repository contains:
- a Godot project file
- autoload scripts
- scene and script placeholders for the vertical slice flow
- content JSON for the first module
- documentation that explains how the scaffold is intended to work

## Immediate Follow-Up After This Step
1. Open the project in Godot and let the editor generate metadata files.
2. Verify scene loading and signal wiring.
3. Replace placeholder labels and buttons with actual storybook UI layouts.
4. Implement the real simulated filesystem model behind command interactions.
5. Add pixel art placeholders for the puppy, Wise Old Bob, creatures, and terminals.
