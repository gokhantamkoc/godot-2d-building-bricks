extends Node

# --- CORE GAME FLOW (Listened to by GameState & ui_core overlays) ---
signal game_started
signal game_paused(is_paused: bool)
signal game_over(final_score: int)
signal level_completed(level_index: int)
signal restart_requested
signal countdown_finished # emitter: Countdown (ui_core CountdownOverlay) when its last step ends and play begins

# --- SCORE & COLLECTIBLES ---
signal score_changed(new_score: int, delta: int)
signal item_collected(item_id: StringName, amount: int) # emitter: Pickup (gd-world-pickup), every collect
signal inventory_changed(item_id: StringName, count: int) # emitter: GameState item tally (add_item / spend_item / reset)

# --- PLAYER & RPG EVENTS (Emitted by combat/RPG bricks, listened to by HUD and GameState) ---
signal player_health_changed(current_hp: float, max_hp: float) # emitter: HealthComponent on the body in group "player" (gd-combat-health)
signal player_died # emitter: HealthComponent (player); GameState listens (-> game_over)
signal player_stat_changed(stat: StringName, current: float, max_value: float) # emitter: StatPoolComponent on the player (gd-rpg-stat-pool): &"mana", &"energy", ...; AdvancedHud listens
signal status_applied(status_id: StringName, display_name: String, icon: Texture2D, duration: float, stacks: int, is_debuff: bool) # emitter: StatusEffectsComponent on the player (gd-rpg-status-effects); duration 0 = until removed; re-applying the same id refreshes it. AdvancedHud listens
signal status_removed(status_id: StringName) # AdvancedHud listens (timed statuses also expire on their own in the HUD)
signal xp_changed(current_xp: int, required_xp: int) # emitter: planned ProgressionComponent (gd-rpg-progression)
signal leveled_up(new_level: int) # emitter: planned ProgressionComponent
signal skill_unlocked(skill_id: StringName) # emitter: planned SkillTreeComponent (gd-rpg-skill-tree)

# --- JUICE & ART POLISH HOOKS (Any brick emits; JuiceManager / AudioManager react. Connect shaders here too) ---
signal camera_shake_requested(intensity: float, duration: float) # JuiceManager: intensity 0..1, seconds
signal hitstop_requested(duration: float) # JuiceManager: real-time seconds of freeze
signal sfx_requested(sfx_name: StringName) # AudioManager

# --- SCENE LOADING (Emitted by SceneLoader around every loading-screen transition) ---
signal loading_started(scene_path: String)
signal loading_finished(scene_path: String)

# --- SAVING (Emitted by SaveManager; show a "Saved" note or play a sound here) ---
signal game_saved(slot: int)
signal game_loaded(slot: int) # the saved level is ready and restored

# --- AUDIO MOOD (Emitted by AudioManager.set_tension; MusicManager fades music layers with it) ---
signal tension_changed(amount: float, duration: float)
