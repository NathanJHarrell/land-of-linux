# Land of Linux Project Plan

## Purpose
Build a browser-first, Godot-based RPG that teaches young children how Linux concepts work through exploration, story, repeatable events, and light command-driven encounters.

This document captures the current agreed direction before implementation starts.

## Project Summary
- Title: `Land of Linux`
- Engine: `Godot 4`
- Primary language: `GDScript`
- Optional tooling: `Python` for offline pipelines only
- Primary platform: `Web browser`
- Save approach: browser local save first, cloud-ready architecture later
- Content architecture: core game plus data-driven content modules

## Audience
- Primary audience for `v1`: ages `4-6`
- Play mode: `parent-and-child co-play`
- Reading assumption: child may be pre-reader or early-reader
- Design response:
  - icon-first interactions
  - real Linux text shown alongside icons
  - parent helper panel for narration and explanation
  - voice support for key scenes and tutorials

## Core Fantasy
- The player is a wolf puppy who is drawn into a living computer world.
- This world is inhabited by animals who were also called into it.
- They solve system problems, build skills, and can eventually ascend into guide roles.
- The puppy is not simply trapped by accident. The system called for a new caretaker.
- Time passes very slowly in the real world while the puppy is inside.
- Long-term secret ending:
  - after mastering all skills and stabilizing the world, the puppy can return home
  - the puppy can still return to the Land of Linux afterward

## Narrative Tone
- Cozy
- Mild peril
- Soft stakes rather than dark stakes
- Conflict comes from glitches, confusion, misplacement, and disorder
- No truly evil or disturbing enemy design for `v1`

## Visual Direction
- Storybook pixel art
- Soft animation rather than complex animation
- Warm, readable shapes
- Friendly animal characters
- Computer-world motifs embedded into a welcoming fantasy world

## Character Setup
- The puppy is player-named.
- The chosen name is also used as the Linux username in paths, normalized to lowercase.
- Example: `/home/luna`
- Character setup in `v1` includes:
  - name entry
  - limited appearance customization
  - male / female / other presentation
  - the `other` option should read as intentionally androgynous

## Mentor Character
- First guide: `Wise Old Bob`
- Inspiration: tribute to RuneScape-style mentor archetypes
- Backstory:
  - Bob was also once pulled into the computer world
  - he solved many problems and ascended into a guide role
  - he mentors the puppy toward the same long-term path

## World Structure
- Regions are based on real Linux directories.
- Early and future directory examples:
  - `/home`
  - `/home/<user>`
  - `/var`
  - `/opt`
  - `/tmp`
  - `/etc`
- `v1` scope:
  - one fully playable region: `/home/<user>`
  - multiple locked paths that tease future regions

## Core Player Goal
- The puppy becomes a caretaker of the computer world.
- Progression loop:
  - explore
  - solve Linux-themed problems
  - gain skills
  - earn tools and commands
  - stabilize more of the system
  - eventually ascend

## Session Design
- Target quest chunk length: `10-15 minutes`
- Frequent checkpoints
- Browser-friendly pacing
- Repeatable content to support long-term grinding

## Learning Model
- Teach real Linux concepts, not fake equivalents.
- Present commands through:
  - icon-first child UI
  - real command text shown alongside
  - optional parent or older-child terminal input
- Wrong command behavior:
  - no harsh punishment
  - hint from Wise Old Bob
  - funny reaction from the target

## Real Paths and Commands
- Teach real Linux paths from the beginning.
- Show actual path strings such as `/home/<user>/Documents`
- Support visual learning with icons and readable world metaphors

## Command Model
- Commands are unlocks.
- Players can only use commands they have learned.
- Starter command unlock order for module one:
  1. `pwd`
  2. `ls`
  3. `cd`
  4. `mv`
- These starter commands are guaranteed story unlocks, not random drops.

## Skills
- Show real `1-99` levels from the start
- Use broad skills rather than one skill per command
- Initial `v1` skills:
  - `Paths` for `pwd` and `cd`
  - `Sorting` for `ls`
  - `Moving` for `mv`
- Skill gain sources:
  - quest completion
  - boss rematches
  - repeatable world activities

## Crafting and Command Upgrades
- Command upgrades should preserve Linux truth.
- Rarity affects support, efficiency, previews, safety, and grind quality.
- Rarity does not change what the underlying Linux command actually means.
- Command rarities:
  - `Common`
  - `Rare`
  - `Legendary`

### Upgrade Logic
- Higher level in a related skill contributes toward crafting progression.
- Higher crafting progression allows command rarity upgrades.
- `v1` includes a `Command Workshop` in `/home/<user>`

### Upgrade Economy
- One main upgrade material family: `System Modules`
- `v1` uses only `Purple Modules`
- Purple Modules drop from misplaced-creature events at a configurable `1/25` rate
- Bosses drop boss-specific tokens
- Each boss victory guarantees `1` token
- First recommended upgrade costs:
  - `Common -> Rare`: `3` boss tokens + `1` Purple Module
  - `Rare -> Legendary`: `7` boss tokens + `2` Purple Modules

## Tool and Item Philosophy
- Rewards should be framed as tools, not weapons
- Bosses are subdued, contained, or reorganized rather than killed
- Example high-value tool:
  - `Quarantine Crate`
  - temporarily traps a glitched file or bot

## Terminal Design
- Two terminal layers:
  - `Guide Terminals`
  - `Event Micro-Terminals`

### Guide Terminals
- Placed at key checkpoints
- Used in tutorials
- Used in boss encounters
- Used for structured teaching and major quest steps

### Event Micro-Terminals
- Triggered by contextual events such as misplaced-creature encounters
- Open a kid-friendly command modal first
- Include an optional parent / older-child terminal underneath
- Only learned commands are usable

## Recurring Event Design
- Exploration can trigger misplaced-creature events
- These events are repeatable and support grinding
- Current creature pairings:
  - `Letter Mice` for text files
  - `Picture Birds` for image files
  - `Song Crickets` for audio files

## Boss Design
- Bosses should be repeatable
- Bosses grow harder over time
- Bosses drop progressively useful rewards
- Fights are multi-step Linux problem-solving encounters, not one-command wins

### First Recurring Boss
- Name: `Old Tanglestack`
- Form: giant stubborn folder with eyes
- Personality:
  - cartoon troublemaker
  - selfish, messy, stubborn
  - not evil or frightening
- Main bad habit:
  - taking file-creatures and stuffing them into the wrong folders

### Boss Encounter Pattern
- locate
- understand the issue
- position or prepare the situation
- apply the correct command
- contain, relocate, or stabilize the boss

## First Playable Prototype Scope
- storybook intro in the real world
- naming and limited character customization
- arrival in `Home Folder Forest`
- first meeting with `Wise Old Bob`
- tutorial for movement and terminals
- `The Lost Files` quest
- recurring misplaced-creature event system
- first `Old Tanglestack` encounter
- save/load support
- modular content loader foundation

## First Quest
- Title: `The Lost Files`
- Summary:
  - recover misplaced file-creatures in `/home/<user>`
  - return them to the correct folders
  - teach visual file/folder relationships first
  - introduce early command interaction in a safe, guided way

## Voice and Audio Plan
- Use voice for:
  - main story scenes
  - tutorials
  - key quest beats
- Side dialogue remains text-first but voice-ready
- Recommended voice workflow:
  - use offline generation
  - pre-generate clips
  - import final audio into Godot
- Planned voice source:
  - edge-tts based asset pipeline supplied by the user
- Different voice profiles can be assigned per character

## Module and Modding Strategy
- Goal: make the game expandable by future official and community modules
- `v1` module is the base command-learning pack around:
  - `pwd`
  - `ls`
  - `cd`
  - `mv`
- Module constraints:
  - content-only packs for `v1`
  - no arbitrary external code execution
- Expected module content:
  - quests
  - dialogue
  - regions
  - bosses
  - rewards
  - skill progression content

## Technical Architecture Direction
- Godot scenes for world, UI, dialogue, terminals, workshop, and encounters
- Data-driven content layer for:
  - module manifests
  - quests
  - commands
  - items
  - bosses
  - dialogue
  - rewards
- Browser-focused packaging from the start
- Local save abstraction designed so cloud support can be added later

## Implementation Phases
### Phase 0: Foundation
- set up Godot project
- set up scene structure
- set up input and browser-safe defaults
- set up data loading for modules
- define save data format

### Phase 1: Vertical Slice
- main menu
- player setup flow
- intro sequence
- Home Folder Forest
- Wise Old Bob dialogue flow
- Guide Terminal prototype
- Event Micro-Terminal prototype
- `The Lost Files`
- first skill XP loop
- first save/load pass

### Phase 2: Boss and Progression Loop
- Old Tanglestack encounter
- boss rematch scaling
- boss token drops
- Purple Module drops from creature events
- Command Workshop
- command rarity upgrade flow

### Phase 3: Polish
- placeholder audio and music
- voice import pipeline
- stronger UI readability
- checkpoint tuning
- browser performance pass

## Open Questions
- Exact Godot version to pin inside the `4.x` line
- Final content file format choice for modules (`JSON`, `TOML`, Godot resources, or hybrid)
- Exact save slot count and profile UI
- Final UI layout for the Parent Helper panel
- Exact formulas for skill XP and rematch difficulty scaling
- Whether command rarity should be represented by stars, color, badges, or mixed visuals
- Final set of future directory regions and the order they unlock
- Detailed story beats after the first chapter

## Immediate Next Step
Write a technical design document for the first vertical slice, then scaffold the Godot project around:
- module loading
- save system
- player setup
- Home Folder Forest
- Wise Old Bob
- command/terminal interaction
