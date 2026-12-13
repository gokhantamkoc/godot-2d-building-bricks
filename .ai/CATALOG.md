# Godot 2D Brick Catalog

> **Core Systems (Already Pre-installed — Do Not Recreate):**
> - `SignalBus` (Autoload, `features/scripts/core/SignalBus.gd`): Global events (`game_started`, `game_paused`, `game_over`, `level_completed`, `restart_requested`, `score_changed`, plus player/RPG and juice hooks).
> - `SettingsManager` (Autoload, `features/scripts/core/SettingsManager.gd`): Audio bus volumes (Master, Music, SFX, optional Dialog), fullscreen, VSync, FPS cap, quality preset / 2D MSAA, persisted to `user://settings.cfg`.
> - `GameState` (Autoload, `features/scripts/core/GameState.gd`): Score, high score, current level, per-run item tally (`add_item` / `has_item` / `spend_item`, emits `inventory_changed`), pause toggle (`ui_cancel`), and run restart.
> - `scenes/ui_core/`: Pre-built `MainMenu.tscn`, `PauseOverlay.tscn`, `SettingsPanel.tscn`, `GameOverOverlay.tscn`, `SaveSlotPanel.tscn` + `SaveSlotEntry.tscn` (see `gd-core-save`), `BasicHud.tscn` (script: `features/scripts/ui/BasicHud.gd`), `AdvancedHud.tscn` + `HudStatBar.tscn` + `HudStatusEntry.tscn` (see `gd-ui-advanced-hud`), `CountdownOverlay.tscn` (see `gd-ui-countdown`), and `LoadingScreen.tscn` (script: `features/scripts/ui/LoadingScreen.gd`).
> - `UiTheme.tres` (`scenes/ui_core/`, project theme via `gui/theme/custom`): One Theme for all UI 2D art (fonts, 9-slice button/panel/slider textures, icons) with variations `MenuPanel`, `TitleLabel`, `OverlayBackdrop`. See skill `gd-core-ui-theme`.
> - `SaveManager` (Autoload, `features/scripts/core/SaveManager.gd`): Saves and loads the whole run: progress, player, and every level visited. Objects opt in with a `Saveable` node; saving is triggered by what you attach (`Checkpoint`, `TimedAutosave`, `LevelAutosave`, the pause menu's Save button) or from code. Slots and file format (binary, encrypted, JSON) in `SaveConfig.tres`; Continue, slot panel, and Load Last Save are in the menus. See skill `gd-core-save`.
> - `SceneLoader` (Autoload, `features/scripts/core/SceneLoader.gd`): All scene changes; low-pressure loading screen (old scene freed first, threaded loading, progress, tips, FPS cap), optional preloading of extra resources. See skill `gd-core-scene-loader`.
> - `AudioManager` (Autoload, `features/scripts/core/AudioManager.gd`): Non-positional SFX (`sfx_requested`), runtime sound manipulation of any bus, `set_tension()`. See skill `gd-core-audio`.
> - `MusicManager` (Autoload, `features/scripts/core/MusicManager.gd`): Crossfading music across scenes, pitch/tempo, synchronized layers, interactive clips. See skill `gd-core-audio`.
> - `JuiceManager` (Autoload, `features/scripts/core/JuiceManager.gd`): Trauma screen shake on the current `Camera2D` and hitstop freeze frames, driven by `SignalBus.camera_shake_requested` / `hitstop_requested`. See skill `gd-core-juice`.
> - `default_bus_layout.tres`: Audio buses `Master`, `Music`, `SFX`, `Dialog`, `Ambience`, `Cave`, `Hall`, `Muffled`.

---

## Movement Bricks (`features/scripts/movement/`)
- **`gd-move-topdown`** (`TopDownMover.gd`): 4/8-directional or grid-snapped movement with dash for Maze Runners, top-down RPGs, and dungeon crawlers.
- **`gd-move-lane`** (`LaneMover.gd`): Lane runner movement: one lane per left/right press with a smooth slide, lanes in any direction (straight or slanted), hop that lifts the sprite and switches off the Hurtbox so ground hazards pass beneath.
- **`gd-move-side-scroller`** (`SideScrollerMover.gd`): Side-view run, gravity, and variable jump (tuned by height and time) with coyote time and jump buffering for platformers and endless runners; optional air jumps, dash, wall slide + wall jump, one-way platform drop, ladders, and auto-run with a speed ramp, each switchable.

## World & Level Generation (`features/scripts/world/`)
- **`gd-world-maze-generator`** (`MazeGenerator.gd`): Procedural DFS grid maze generator onto a `TileMapLayer` with start and exit coordinates.
- *(Planned)* **`gd-world-chunk-spawner`** (`ChunkSpawner2D.gd`): Infinite horizontal platform, obstacle, and loot chunk recycler.
- **`gd-world-pickup`** (`Pickup.gd` + `PickupMagnet.gd`): Area2D collectible (coins, keys, potions, mana, ammo, loot) that emits `collected` and `SignalBus.item_collected`; optional score, heal, stat restore, buff, and inventory tally; pickup-side and player-side magnet; collect pop + SoundComponent sound; idle bob, despawn blink, respawn, and `spawn_drop()` pop-out, each switchable.
- **`gd-world-checkpoint`** (`Checkpoint.gd`): Area2D flag / bonfire / save crystal that saves the game when the player touches it and is where the player comes back after dying or loading; only the last one touched is active.
- **`gd-world-spawner`** (`Spawner.gd`): Timed spawning of weighted random scenes at Marker2D points (interval range, alive/total limits, no-repeat points, `spawned` signal) for runner obstacles and collectibles, arena trickles, falling objects. *(Planned: wave lists.)*
- **`gd-world-parallax`** (`ParallaxBackdrop.gd` + `BackdropLayer.gd`): Layered 2D depth from far sky to foreground: one `depth` per layer sets scroll speed, draw order, and size while zooming; endless repeat, drift (clouds, fog), depth haze and blur, foreground that fades while it covers the player, and `fade_in()` / `fade_out()` between backdrops, each switchable. Follows the current `Camera2D` by itself.
- *(Planned, optional)* **`gd-world-backdrop-3d`** (`Backdrop3D.gd`): 2.5D look: a visual-only 3D scene drawn behind the 2D game, with a `Camera3D` matched to the current `Camera2D` (position, zoom, shake). Gameplay, physics, and HUD stay 2D; only for games that need what parallax cannot do.

## Camera (`features/scripts/camera/`)
- **`gd-camera-follow`** (`CameraFollow.gd` + `CameraRoom.gd`): Camera2D follow with smoothing, dead zone, velocity look-ahead, platformer vertical mode (ignores jumps), smooth zoom, and a temporary focus on a boss or door; `CameraRoom` zones give per-room limits and zoom with a glide between rooms. Shake stays in the core `JuiceManager`.

## Audio (`features/scripts/audio/`)
- **`gd-audio-sound-component`** (`SoundComponent.gd`): Positional, polyphonic sounds for any entity, driven by `state_changed` / `action_triggered` like animations; hearing range presets NEAR / LOCAL / FAR; realistic distance (inverse-distance loudness, air absorption) and echo in AcousticZones.
- **`gd-audio-acoustic-zone`** (`AcousticZone.gd`): Area2D that makes a region sound like a cave, hall, or muffled space.
- **`gd-audio-ambience-zone`** (`AmbienceZone.gd`): Area2D background loop + random positional spot sounds, crossfading between zones.
- **`gd-audio-music-zone`** (`MusicZone.gd`): Area2D that switches music while the player is inside.

## RPG & Progression (`features/scripts/rpg/`)
- **`gd-rpg-stat-pool`** (`StatPoolComponent.gd`): Spendable, regenerating resource (mana, energy, stamina, ammo) with `spend()` / `restore()` and regen delay; the player's pools emit `SignalBus.player_stat_changed` for the HUD.
- **`gd-rpg-status-effects`** (`StatusEffectsComponent.gd` + `StatusEffect.gd`): Timed or permanent buffs/debuffs as resources for any actor, from the start, a `Pickup`, or code; stacks, and HUD display through `SignalBus.status_applied` / `status_removed`. Provides all invulnerability: while active (shield, dodge, respawn) or after every N hits (player, boss). *(Planned: tick damage/heal, stat and speed modifiers.)*
- *(Planned)* **`gd-rpg-progression`** (`ProgressionComponent.gd`): XP tracking, level-up curves, and stat scaling.
- *(Planned)* **`gd-rpg-skill-tree`** (`SkillTreeComponent.gd`): Resource-driven unlockable passives and abilities.

## UI (`features/scripts/ui/`)
- **`gd-ui-art-controls`** (`ArtButton.gd`, `ArtCheckButton.gd`, `ArtOptionButton.gd`, `ArtSlider.gd`, `ArtPanel.gd` + `UiArt.gd` helpers): Standard controls with TextureButton-style per-state art slots (normal / hover / pressed / focused / disabled, 9-slice), switch, arrow, list, track / fill / grabber and frame textures; empty slots fall back to the theme. Used by every `ui_core` menu. Bars use the native `TextureProgressBar`.
- **`gd-ui-countdown`** (`Countdown.gd` + `scenes/ui_core/CountdownOverlay.tscn`): Pre-start "3, 2, 1, GO!" overlay with optional press-to-start prompt; pauses the game until done, replays on restart, emits `SignalBus.countdown_finished`.
- **`gd-ui-feel`** (`UiFeel.gd` + `UiFeelProfile.gd`): One node per menu adds hover/focus scale, press punch, and hover / press / toggle / slide sounds to every button and slider; settings in a shared `UiFeelProfile` (`scenes/ui_core/UiFeelProfile.tres`, off by default).
- **`gd-ui-advanced-hud`** (`AdvancedHud.gd` extends `BasicHud`, `HudStatBar.gd`, `HudStatusRow.gd`, `HudStatusEntry.gd`): HUD where the developer drops in `HudIconBar`s (hearts / lives as icons) and `HudStatBar`s (health, mana, energy, any stat: smooth fill, damage trail, value text, low-value pulse) and `HudStatusRow`s (buffs/debuffs as Label, Icon + Label, or Icon, with countdown and stacks), fed from `SignalBus`. The same bar works as an enemy/boss world bar bound to a `HealthComponent`.

## Combat & Game Feel (`features/scripts/combat/` & `features/scripts/vfx/`)
- **`gd-combat-health`** (`combat/HealthComponent.gd`): Hit points, knockback (moves the body itself, any mover keeps working), hit shake/hitstop requests, and configurable death (`die` state, disable collisions or free); invulnerability comes from `gd-rpg-status-effects`; the player's copy emits `SignalBus.player_health_changed` / `player_died`.
- **`gd-combat-hitbox`** (`combat/Hitbox.gd` + `combat/Hurtbox.gd`): Area2D pair carrying damage and knockback; targets picked by physics layers + groups (`target_groups`); contact damage with re-hit delay or attack windows (`activate_for`); the hurtbox forwards hits to `HealthComponent`.
- **`gd-combat-projectile`** (`combat/ProjectileShooter.gd` + `combat/Projectile.gd`): Weapons for players, ranged enemies, turrets, and traps. Aim by facing, mouse / right stick, nearest target with line of sight, or fixed; fire rate, spread and full circles, bursts, charge shots, stat cost, magazine + reload (shown in the HUD). Projectiles fly straight, in an arc, or homing, and can pierce, bounce, and explode; reused, and never skip thin walls.
- **`gd-vfx-shatter`** (`vfx/ShatterComponent.gd`): Splits a sprite or TileMapLayer tile into 2..10 random UV-mapped polygon pieces that fly apart (no particles), for mining rocks/ore, breaking walls, cracking ice.
- **`gd-vfx-particles`** (`vfx/GenericParticles2D.gd`): GPUParticles2D with one-click presets (rain, snow, waterfall, leaves, tornado, fireflies, fire, neon, magic, trail, explosion, sparks, dust, smoke), quick knobs (area, size, tint, glow, density, wind), emission along any Line2D/Path2D/Polygon2D outline, self-freeing `burst()` copies, and `action_triggered` / `state_changed` wiring.
- *(Planned)* **`gd-vfx-squash-stretch`** (`vfx/SquashStretch.gd`): Squash-and-stretch scale punches on a sprite, triggered by `action_triggered` / `state_changed` (jump, land, hit). Screen shake and hitstop are in the core `JuiceManager`.

## AI & Behaviour (`features/scripts/ai/`)
- **`gd-ai-state-machine`** (`StateMachine.gd` + `State.gd` / `StateResource.gd`): Finite state machine for players, enemies, and bosses. States are shared `.tres` files for simple actors or child nodes for complex ones (the skill says when to use which); they end by time, by a component's action (hurt -> stunned), or from code. Each state lets the mover run or pauses it, and its id is the animation and sound name.
- *(Planned)* **`gd-ai-enemy`** (`EnemyAI.gd`): Perception-driven enemy/NPC brain. Hearing: ray-traced check of footsteps and noises (blocked by walls). Vision: ray-traced sight while patrolling, spotting the player or other NPCs. Tracking: shortest-path pursuit. Engages by catching or hitting from distance; when the target leaves range it returns to its previous task or position. Difficulty modifiers scale perception, reaction, and aggression. For Stealth and 2D RTS games.
