extends Node
## Global game-feel service (Autoload): trauma screen shake and hitstop freeze frames.
##
## Any brick asks for juice through SignalBus and never looks for the camera itself:
##     SignalBus.camera_shake_requested.emit(0.5, 0.3)   # intensity 0..1, duration in seconds
##     SignalBus.hitstop_requested.emit(0.08)            # freeze the game for 80 ms
## (or call JuiceManager.shake() / JuiceManager.hitstop() directly).
##
## Shake moves the CURRENT Camera2D (viewport.get_camera_2d()) through its `offset`, so it needs no
## wiring. Only the shake's own part of the offset is added and removed, so offsets set by other code
## (look-ahead, cutscenes) are kept. CanvasLayer UI does not shake.
## Hitstop sets Engine.time_scale (physics, animations, tweens and timers freeze) for real-time ms.
## Everything stops and is restored when the scene changes (restart, menu).

# --- Shake tuning (tweak from code if needed, e.g. in Main._ready()) ---
var shake_enabled: bool = true                    # false = requests are ignored (e.g. a reduced-motion option)
var shake_max_offset: Vector2 = Vector2(24, 16)   # pixels at full trauma
var shake_frequency: float = 18.0                 # noise speed: higher = more jittery
var shake_exponent: float = 2.0                   # offset = trauma^exponent: small hits stay subtle

# --- Hitstop tuning ---
var hitstop_time_scale: float = 0.0               # 0 = full freeze, 0.05 = near-freeze (slow-mo feel)
var hitstop_max_duration: float = 0.3             # safety cap per request, in seconds

## Current shake trauma, 0.0 .. 1.0. Read-only; use shake().
var trauma: float = 0.0
## True while a hitstop holds Engine.time_scale. Read-only; use hitstop().
var is_hitstopped: bool = false

var _decay: float = 0.0              # trauma lost per second
var _noise := FastNoiseLite.new()
var _noise_time: float = 0.0
var _camera: Camera2D
var _applied_offset := Vector2.ZERO  # the shake's part of _camera.offset
var _last_usec: int = 0
var _hitstop_end_msec: int = 0
var _saved_time_scale: float = 1.0

func _ready() -> void:
	# Runs during pause and at time_scale 0, so a hitstop always ends on time.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_noise.seed = randi()
	_noise.frequency = 1.0
	_noise_time = randf_range(100.0, 1000.0) # away from the origin, where simplex noise is ~0
	_last_usec = Time.get_ticks_usec()
	SignalBus.camera_shake_requested.connect(shake)
	SignalBus.hitstop_requested.connect(hitstop)
	get_tree().scene_changed.connect(reset_all)

# ==============================================================================
# PUBLIC API
# ==============================================================================
## Adds trauma (0..1) that fades to zero over `duration` seconds. A weaker request during a stronger
## shake does not cut it short; a longer one extends it.
func shake(intensity: float, duration: float) -> void:
	if not shake_enabled or intensity <= 0.0:
		return
	var remaining := maxf(duration, 0.01)
	if _decay > 0.0:
		remaining = maxf(remaining, trauma / _decay)
	trauma = clampf(maxf(trauma, intensity), 0.0, 1.0)
	_decay = trauma / remaining

## Freezes the game (Engine.time_scale = hitstop_time_scale) for `duration` real-time seconds.
## Overlapping requests extend the freeze instead of stacking.
func hitstop(duration: float) -> void:
	duration = minf(duration, hitstop_max_duration)
	if duration <= 0.0:
		return
	var end_msec := Time.get_ticks_msec() + int(duration * 1000.0)
	if is_hitstopped:
		_hitstop_end_msec = maxi(_hitstop_end_msec, end_msec)
		return
	_saved_time_scale = Engine.time_scale
	Engine.time_scale = hitstop_time_scale
	_hitstop_end_msec = end_msec
	is_hitstopped = true

## Stops any shake and hitstop at once (called automatically on scene change).
func reset_all() -> void:
	trauma = 0.0
	_decay = 0.0
	_release_camera()
	if is_hitstopped:
		_end_hitstop()

# ==============================================================================
# INTERNALS
# ==============================================================================
func _process(_delta: float) -> void:
	# Real (unscaled) time: the shake keeps going during a hitstop, and stops while paused.
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_usec) / 1_000_000.0, 0.1)
	_last_usec = now

	if is_hitstopped and Time.get_ticks_msec() >= _hitstop_end_msec:
		_end_hitstop()

	if get_tree().paused:
		return
	_update_shake(dt)

func _update_shake(dt: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera != _camera:
		_release_camera()
		_camera = camera

	if not shake_enabled:
		trauma = 0.0

	if trauma > 0.0 and _camera != null:
		_noise_time += dt * shake_frequency
		var amount := pow(trauma, shake_exponent)
		var wobble := Vector2(_noise.get_noise_2d(_noise_time, 0.0), _noise.get_noise_2d(0.0, _noise_time))
		var new_offset := shake_max_offset * amount * wobble
		_camera.offset += new_offset - _applied_offset
		_applied_offset = new_offset
	else:
		_release_camera()

	trauma = maxf(trauma - _decay * dt, 0.0)
	if trauma <= 0.0:
		_decay = 0.0

func _release_camera() -> void:
	if is_instance_valid(_camera):
		_camera.offset -= _applied_offset
	else:
		_camera = null
	_applied_offset = Vector2.ZERO

func _end_hitstop() -> void:
	Engine.time_scale = _saved_time_scale
	is_hitstopped = false
