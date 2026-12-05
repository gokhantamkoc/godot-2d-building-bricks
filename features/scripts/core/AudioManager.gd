extends Node
## Global audio service (Autoload).
##
## 1. Non-positional one-shots (UI clicks, pickups, stingers):
##      AudioManager.register_sfx(&"pickup", preload("res://.../pickup.ogg"))
##      SignalBus.sfx_requested.emit(&"pickup")        # or AudioManager.play_sfx(stream)
## 2. Runtime sound manipulation of ANY bus from code (tension, fear, underwater, slow-mo...):
##      AudioManager.set_bus_lowpass(&"Ambience", 800.0, 2.0)
##      AudioManager.tween_bus_effect(&"SFX", &"AudioEffectDistortion", &"drive", 0.6, 1.0)
## 3. Mood preset: AudioManager.set_tension(0.0 .. 1.0, duration)
##
## Every manipulation is undone automatically when the scene changes (restart, menu).

## Effect property values that mean "no change". Reaching one disables the effect again (zero CPU cost).
const NEUTRAL := {
	&"AudioEffectAmplify:volume_db": 0.0,
	&"AudioEffectLowPassFilter:cutoff_hz": 20000.0,
	&"AudioEffectReverb:wet": 0.0,
	&"AudioEffectPitchShift:pitch_scale": 1.0,
	&"AudioEffectDistortion:drive": 0.0,
}
const FULL_CUTOFF_HZ := 20000.0

# --- Tension preset (tweak from code if needed) ---
var tension_ambience_duck_db: float = -18.0   # ambience gets quieter...
var tension_world_cutoff_hz: float = 1500.0   # ...and duller (the world "closes in")
var tension_sfx_reverb_wet: float = 0.25      # sounds get an eerie tail
var pause_music_cutoff_hz: float = 900.0      # music is muffled while paused

## Current tension, 0.0 (calm) .. 1.0 (max). Read-only; use set_tension().
var tension: float = 0.0

var _sfx_library: Dictionary[StringName, AudioStream] = {}
var _sfx_playbacks: Dictionary[StringName, AudioStreamPlaybackPolyphonic] = {} # one polyphonic player per bus
var _tweens: Dictionary = {}   # "bus:Class:property" -> Tween
var _touched: Dictionary = {}  # "bus:Class:property" -> [bus_idx, fx_idx, property, original_value, original_enabled]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # UI sounds and fades keep working while paused
	SignalBus.sfx_requested.connect(play_sfx_by_name)
	SignalBus.game_paused.connect(_on_game_paused)
	get_tree().scene_changed.connect(reset_all)

# ==============================================================================
# NON-POSITIONAL SFX
# ==============================================================================
func register_sfx(sfx_name: StringName, stream: AudioStream) -> void:
	_sfx_library[sfx_name] = stream

func register_sfx_library(sounds: Dictionary) -> void:
	for sfx_name in sounds:
		_sfx_library[StringName(sfx_name)] = sounds[sfx_name]

## Plays a registered sound. Unknown names are ignored silently (sounds are added during the art/audio pass).
func play_sfx_by_name(sfx_name: StringName, volume_db: float = 0.0, pitch_scale: float = 1.0) -> int:
	return play_sfx(_sfx_library.get(sfx_name), volume_db, pitch_scale)

## Returns a voice id (use with stop_sfx) or -1. Tip: use an AudioStreamRandomizer for natural variation.
func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0, bus: StringName = &"SFX") -> int:
	if stream == null:
		return -1
	return _get_playback(bus).play_stream(stream, 0.0, volume_db, pitch_scale, AudioServer.PLAYBACK_TYPE_DEFAULT, bus)

func stop_sfx(voice_id: int, bus: StringName = &"SFX") -> void:
	if voice_id >= 0 and _sfx_playbacks.has(bus):
		_sfx_playbacks[bus].stop_stream(voice_id)

func _get_playback(bus: StringName) -> AudioStreamPlaybackPolyphonic:
	if not _sfx_playbacks.has(bus):
		var player := AudioStreamPlayer.new()
		player.name = "Sfx_%s" % bus
		player.bus = bus
		var poly := AudioStreamPolyphonic.new()
		poly.polyphony = 32
		player.stream = poly
		add_child(player)
		player.play()
		_sfx_playbacks[bus] = player.get_stream_playback()
	return _sfx_playbacks[bus]

# ==============================================================================
# SOUND MANIPULATION (any bus, any AudioEffect)
# ==============================================================================
## Generic primitive: tweens `property` of the first `effect_class` on `bus` to `value`.
## The effect is enabled automatically; if the bus has no such effect it is added.
## Examples: (&"SFX", &"AudioEffectDistortion", &"drive", 0.5) / (&"Music", &"AudioEffectChorus", &"wet", 0.4)
func tween_bus_effect(bus: StringName, effect_class: StringName, property: StringName, value: Variant, duration: float = 0.5) -> Tween:
	var bus_idx := AudioServer.get_bus_index(bus)
	if bus_idx == -1:
		push_warning("AudioManager: bus '%s' does not exist." % bus)
		return null
	var fx_idx := _find_or_add_effect(bus_idx, effect_class)
	if fx_idx == -1:
		return null
	var effect := AudioServer.get_bus_effect(bus_idx, fx_idx)
	var key := "%s:%s:%s" % [bus, effect_class, property]

	_kill_tween(key)
	if not _touched.has(key):
		_touched[key] = [bus_idx, fx_idx, property, effect.get(property), AudioServer.is_bus_effect_enabled(bus_idx, fx_idx)]
	AudioServer.set_bus_effect_enabled(bus_idx, fx_idx, true)

	var tween := create_tween()
	tween.tween_property(effect, NodePath(property), value, maxf(duration, 0.001))
	var neutral: Variant = NEUTRAL.get(StringName("%s:%s" % [effect_class, property]))
	var is_number := value is float or value is int
	if neutral != null and is_number and is_equal_approx(float(value), float(neutral)) and not _touched[key][4]:
		tween.tween_callback(AudioServer.set_bus_effect_enabled.bind(bus_idx, fx_idx, false))
	_tweens[key] = tween
	return tween

## Volume offset on top of the player's settings volume (ducking / swelling). 0 dB = unchanged.
func duck_bus(bus: StringName, volume_db: float, duration: float = 0.5) -> Tween:
	return tween_bus_effect(bus, &"AudioEffectAmplify", &"volume_db", volume_db, duration)

## Muffles a bus (underwater, behind walls, dazed, fear). 20000 Hz = unchanged.
func set_bus_lowpass(bus: StringName, cutoff_hz: float, duration: float = 0.5) -> Tween:
	return tween_bus_effect(bus, &"AudioEffectLowPassFilter", &"cutoff_hz", cutoff_hz, duration)

## Echo amount (0 = dry). Works on world buses too, e.g. (&"Cave", 0.8) for a deeper cave.
func set_bus_reverb(bus: StringName, wet: float, duration: float = 0.5) -> Tween:
	return tween_bus_effect(bus, &"AudioEffectReverb", &"wet", wet, duration)

## Pitch without changing speed (scary low voices < 1.0, chipmunk > 1.0). 1.0 = unchanged.
func set_bus_pitch(bus: StringName, pitch_scale: float, duration: float = 0.5) -> Tween:
	return tween_bus_effect(bus, &"AudioEffectPitchShift", &"pitch_scale", pitch_scale, duration)

## Mood preset. 0 = calm, 1 = maximum tension. Ambience ducks and dulls, SFX get a reverb tail,
## and MusicManager fades in the extra layers of an AudioStreamSynchronized track.
## Listen to SignalBus.tension_changed for your own reactions (heartbeat, vignette shader...).
func set_tension(amount: float, duration: float = 1.0) -> void:
	tension = clampf(amount, 0.0, 1.0)
	duck_bus(&"Ambience", lerpf(0.0, tension_ambience_duck_db, tension), duration)
	set_bus_lowpass(&"Ambience", _lerp_cutoff(tension_world_cutoff_hz, tension), duration)
	set_bus_reverb(&"SFX", lerpf(0.0, tension_sfx_reverb_wet, tension), duration)
	SignalBus.tension_changed.emit(tension, duration)

## Restores every effect touched on `bus` to its original value.
func reset_bus(bus: StringName, duration: float = 0.0) -> void:
	for key in _touched.keys():
		if String(key).begins_with("%s:" % bus):
			_restore(key, duration)

## Restores all manipulated effects and sets tension back to 0. Called on every scene change.
func reset_all(duration: float = 0.0) -> void:
	for key in _touched.keys():
		_restore(key, duration)
	tension = 0.0
	SignalBus.tension_changed.emit(0.0, duration)

func _restore(key: String, duration: float) -> void:
	_kill_tween(key)
	var data: Array = _touched[key]
	var bus_idx: int = data[0]
	var fx_idx: int = data[1]
	var effect := AudioServer.get_bus_effect(bus_idx, fx_idx)
	_touched.erase(key)
	if duration <= 0.0:
		effect.set(data[2], data[3])
		AudioServer.set_bus_effect_enabled(bus_idx, fx_idx, data[4])
		return
	var tween := create_tween()
	tween.tween_property(effect, NodePath(data[2]), data[3], duration)
	tween.tween_callback(AudioServer.set_bus_effect_enabled.bind(bus_idx, fx_idx, data[4]))
	_tweens[key] = tween

func _find_or_add_effect(bus_idx: int, effect_class: StringName) -> int:
	for i in AudioServer.get_bus_effect_count(bus_idx):
		if AudioServer.get_bus_effect(bus_idx, i).is_class(effect_class):
			return i
	var effect: AudioEffect = null
	if ClassDB.class_exists(effect_class):
		effect = ClassDB.instantiate(effect_class) as AudioEffect
	if effect == null:
		push_warning("AudioManager: '%s' is not an AudioEffect class." % effect_class)
		return -1
	AudioServer.add_bus_effect(bus_idx, effect)
	var fx_idx := AudioServer.get_bus_effect_count(bus_idx) - 1
	AudioServer.set_bus_effect_enabled(bus_idx, fx_idx, false)
	return fx_idx

func _kill_tween(key: String) -> void:
	if _tweens.has(key):
		var tween: Tween = _tweens[key]
		if tween and tween.is_valid():
			tween.kill()
		_tweens.erase(key)

## Frequency sweeps sound even when interpolated exponentially.
func _lerp_cutoff(target_hz: float, weight: float) -> float:
	return FULL_CUTOFF_HZ * pow(target_hz / FULL_CUTOFF_HZ, weight)

func _on_game_paused(is_paused: bool) -> void:
	set_bus_lowpass(&"Music", pause_music_cutoff_hz if is_paused else FULL_CUTOFF_HZ, 0.25)
