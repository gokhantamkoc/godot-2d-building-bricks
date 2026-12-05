extends Node

# --- CORE GAME FLOW (Listened to by GameState & ui_core overlays) ---
signal game_started
signal game_paused(is_paused: bool)
signal game_over(final_score: int)
signal level_completed(level_index: int)
signal restart_requested

# --- SCORE & COLLECTIBLES ---
signal score_changed(new_score: int, delta: int)
signal item_collected(item_id: StringName, amount: int)

# --- PLAYER & RPG EVENTS (Emitted by movement/RPG bricks, listened to by HUD) ---
signal player_health_changed(current_hp: float, max_hp: float)
signal player_died
signal xp_changed(current_xp: int, required_xp: int)
signal leveled_up(new_level: int)
signal skill_unlocked(skill_id: StringName)

# --- JUICE & ART POLISH HOOKS (Connect your Camera2D, Audio, or Shaders here) ---
signal camera_shake_requested(intensity: float, duration: float)
signal hitstop_requested(duration: float)
signal sfx_requested(sfx_name: StringName)

# --- SCENE LOADING (Emitted by SceneLoader around every loading-screen transition) ---
signal loading_started(scene_path: String)
signal loading_finished(scene_path: String)

# --- AUDIO MOOD (Emitted by AudioManager.set_tension; MusicManager fades music layers with it) ---
signal tension_changed(amount: float, duration: float)
