class_name SoundComponent
extends Node
## Positional sounds for ANY entity (Player, Enemy, NPC, animal, prop) — the audio twin of AnimatedSprite2D.
##
## Put it under the entity's `Components` node (or directly under the entity). It listens to the same
## signals as the animation wiring, so sound names = state / action names:
##   state_changed(&"walk")       -> plays sounds[&"walk"] until the state changes (a looping stream), or
##                                   re-plays it every repeat_intervals[&"walk"] seconds (single-step samples)
##   action_triggered(&"dash_start") -> plays sounds[&"dash_start"] once
## Sounds can overlap (polyphonic). Tip: use AudioStreamRandomizer streams for natural variation.
##
## Distance (realistic_distance): loudness follows the real-world inverse-distance law (-6 dB per
## doubling), far sounds get duller (air absorption), and sound is routed through the AcousticZone it
## is emitted in (a far cave bear = quiet + muffled + echo).
##
## Code control:  var id := sound.play(&"roar", 0.0, 0.8)   sound.set_voice_pitch(id, 0.6)   sound.stop(id)
##                sound.player.pitch_scale / volume_db can be tweened for all voices at once.

enum HearingRange {
	NEAR,   ## full volume up to 60 px, silent at 800 px: footsteps, cloth, small props
	LOCAL,  ## full volume up to 150 px, silent at 2000 px: crickets, a door, an enemy grunt
	FAR,    ## full volume up to 400 px, silent at 6000 px: a bear roar, explosion, bell across a big open area
	CUSTOM, ## use custom_reference_distance / custom_max_distance
}

## [reference_distance px, max_distance px]. Within reference_distance the sound is at full volume; beyond it
## loudness drops 6 dB per doubling of distance, fading to silence at max_distance.
## FAR: -4 dB at 600 px, -10 dB at 1000 px, -18 dB at 2000 px, -26 dB at 3500 px.
const RANGE_SETTINGS := {
	HearingRange.NEAR: [60.0, 800.0],
	HearingRange.LOCAL: [150.0, 2000.0],
	HearingRange.FAR: [400.0, 6000.0],
}
const FULL_CUTOFF_HZ := 20000.0
const BUILTIN_ATTENUATION := 2.0 # Godot's curve exponent when realistic_distance is off

## Sound name (state or action) -> stream. Left empty for the developer's audio pass.
@export var sounds: Dictionary[StringName, AudioStream] = {}
@export var hearing_range: HearingRange = HearingRange.NEAR
@export var bus: StringName = &"SFX"
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
@export_range(1, 32) var max_voices: int = 8
## State sounds that repeat at a fixed interval while the state lasts, e.g. {&"walk": 0.45, &"run": 0.3}.
## Use for single-hit samples (footsteps, breathing, engine chugs); each repeat re-picks AudioStreamRandomizer variations.
@export var repeat_intervals: Dictionary[StringName, float] = {}

@export_group("Distance")
## Real-world distance: inverse-distance loudness, air absorption (far = duller) and AcousticZone routing.
## Uses one small private audio bus per component. Off = Godot's built-in 2D falloff only.
@export var realistic_distance: bool = true
## Low-pass cutoff when the listener is at max distance (lower = duller far sounds).
@export var far_cutoff_hz: float = 800.0
## Physics layers of the AcousticZones this sound reacts to (like AudioStreamPlayer2D.area_mask).
@export_flags_2d_physics var zone_mask: int = 1

@export_group("Custom Range")
@export var custom_reference_distance: float = 150.0
@export var custom_max_distance: float = 2000.0
## Only used when realistic_distance is off.
@export var custom_attenuation: float = 2.0

## The AudioStreamPlayer2D created at runtime as a child of the entity (follows it).
var player: AudioStreamPlayer2D

var _playback: AudioStreamPlaybackPolyphonic
var _state_voice: int = -1
var _state: StringName = &""
var _repeat_timer: Timer
var _private_bus: StringName = &""   # "SoundComponent_<id>": [LowPassFilter] -> zone bus or `bus`
var _filter: AudioEffectLowPassFilter
var _send_bus: StringName = &""
var _reference_distance: float = 150.0
var _zone_query := PhysicsPointQueryParameters2D.new()

func _ready() -> void:
	var host := get_parent() as Node2D
	if not host and get_parent():
		host = get_parent().get_parent() as Node2D
	assert(host != null, "SoundComponent must be a child of a Node2D entity or of its Components node")

	player = AudioStreamPlayer2D.new()
	player.name = "SoundComponentPlayer"
	player.bus = bus
	player.area_mask = zone_mask # built-in AcousticZone routing (used when realistic_distance is off)
	player.volume_db = volume_db
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = max_voices
	player.stream = poly
	apply_hearing_range()

	if realistic_distance:
		_create_private_bus()
		player.bus = _private_bus
		player.area_mask = 0 # zones are routed manually so the distance filter stays in the chain
		_zone_query.collide_with_areas = true
		_zone_query.collide_with_bodies = false
		_zone_query.collision_mask = zone_mask
	set_physics_process(realistic_distance)

	player.tree_entered.connect(_on_player_entered_tree, CONNECT_ONE_SHOT)
	host.add_child.call_deferred(player) # host is still setting up its children

	_repeat_timer = Timer.new()
	_repeat_timer.name = "RepeatTimer"
	_repeat_timer.timeout.connect(_on_repeat_timeout)
	add_child(_repeat_timer)

	_connect_sibling_signals()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _private_bus != &"":
		var idx := AudioServer.get_bus_index(_private_bus)
		if idx != -1:
			AudioServer.remove_bus(idx)

## Re-applies hearing_range (call after changing it from code).
func apply_hearing_range() -> void:
	if not player:
		return
	var preset: Array = RANGE_SETTINGS.get(hearing_range, [custom_reference_distance, custom_max_distance])
	_reference_distance = maxf(preset[0], 1.0)
	player.max_distance = preset[1]
	if realistic_distance:
		player.attenuation = 1.0 # Godot's curve only adds the final fade to silence
	else:
		player.attenuation = custom_attenuation if hearing_range == HearingRange.CUSTOM else BUILTIN_ATTENUATION

## Plays sounds[sound_name]. Returns a voice id (or -1 if the name has no stream yet).
func play(sound_name: StringName, voice_volume_db: float = 0.0, pitch_scale: float = 1.0) -> int:
	return play_stream(sounds.get(sound_name), voice_volume_db, pitch_scale)

func play_stream(stream: AudioStream, voice_volume_db: float = 0.0, pitch_scale: float = 1.0) -> int:
	if stream == null or _playback == null:
		return -1
	return _playback.play_stream(stream, 0.0, voice_volume_db, pitch_scale, AudioServer.PLAYBACK_TYPE_DEFAULT, player.bus)

func stop(voice_id: int) -> void:
	if _playback and voice_id >= 0:
		_playback.stop_stream(voice_id)

func stop_all() -> void:
	if player:
		player.stop()
		player.play()
		_playback = player.get_stream_playback()
	_state_voice = -1

func is_voice_playing(voice_id: int) -> bool:
	return _playback != null and voice_id >= 0 and _playback.is_stream_playing(voice_id)

func set_voice_pitch(voice_id: int, pitch_scale: float) -> void:
	if _playback and voice_id >= 0:
		_playback.set_stream_pitch_scale(voice_id, pitch_scale)

func set_voice_volume(voice_id: int, voice_volume_db: float) -> void:
	if _playback and voice_id >= 0:
		_playback.set_stream_volume(voice_id, voice_volume_db)

## The bus this component's sound currently goes to after the distance filter (zone bus or `bus`).
func get_output_bus() -> StringName:
	return _send_bus if realistic_distance else player.bus

# ==============================================================================
# REALISTIC DISTANCE (loudness + air absorption) + ACOUSTIC ZONE ROUTING
# ==============================================================================
func _physics_process(_delta: float) -> void:
	if not player or not player.is_inside_tree():
		return
	var bus_idx := AudioServer.get_bus_index(_private_bus)
	if bus_idx == -1:
		return

	var distance := player.global_position.distance_to(_listener_position())
	# Inverse-distance law: -6 dB per doubling beyond the reference distance
	AudioServer.set_bus_volume_db(bus_idx, -20.0 * log(maxf(distance, _reference_distance) / _reference_distance) / log(10.0))
	# Air absorption: high frequencies fade with distance
	var weight := clampf(distance / maxf(player.max_distance, 1.0), 0.0, 1.0)
	_filter.cutoff_hz = FULL_CUTOFF_HZ * pow(far_cutoff_hz / FULL_CUTOFF_HZ, weight)
	AudioServer.set_bus_effect_enabled(bus_idx, 0, weight > 0.02)

	var target := bus
	if zone_mask != 0:
		_zone_query.position = player.global_position
		for hit in player.get_world_2d().direct_space_state.intersect_point(_zone_query, 8):
			var area := hit.collider as Area2D
			if area and area.audio_bus_override and AudioServer.get_bus_index(area.audio_bus_name) != -1:
				target = area.audio_bus_name
				break
	if target != _send_bus:
		_send_bus = target
		AudioServer.set_bus_send(bus_idx, target)

func _create_private_bus() -> void:
	_private_bus = StringName("SoundComponent_%d" % get_instance_id())
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, _private_bus)
	_send_bus = bus
	AudioServer.set_bus_send(idx, bus)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = FULL_CUTOFF_HZ
	AudioServer.add_bus_effect(idx, _filter, 0)
	AudioServer.set_bus_effect_enabled(idx, 0, false)

## Where Godot hears 2D audio from: the current AudioListener2D, else the camera, else the screen centre.
func _listener_position() -> Vector2:
	var viewport := player.get_viewport()
	var listener := viewport.get_audio_listener_2d()
	if listener:
		return listener.global_position
	var camera := viewport.get_camera_2d()
	if camera:
		return camera.get_screen_center_position()
	return viewport.get_canvas_transform().affine_inverse() * (viewport.get_visible_rect().size * 0.5)

# ==============================================================================
# SIGNAL WIRING
# ==============================================================================
func _on_player_entered_tree() -> void:
	player.play()
	_playback = player.get_stream_playback()

func _connect_sibling_signals() -> void:
	# Siblings (components next to it) and the parent itself (a scripted entity such as a Pickup).
	for sibling in [get_parent()] + get_parent().get_children():
		if sibling == self:
			continue
		if sibling.has_signal("state_changed"):
			sibling.connect("state_changed", _on_state_changed)
		if sibling.has_signal("action_triggered"):
			sibling.connect("action_triggered", _on_action_triggered)

func _on_state_changed(new_state: StringName) -> void:
	var old_interval: float = repeat_intervals.get(_state, 0.0)
	if old_interval > 0.0:
		# Let the last repeated hit (footstep) finish, but never longer than one interval,
		# so a looping stream used by mistake cannot keep playing.
		_stop_later(_state_voice, old_interval)
	else:
		stop(_state_voice)
	_repeat_timer.stop()
	_state = new_state
	_state_voice = play(new_state)
	if repeat_intervals.get(new_state, 0.0) > 0.0:
		_repeat_timer.start(repeat_intervals[new_state])

func _on_repeat_timeout() -> void:
	# Each repeat replaces the previous hit: voices never pile up, whatever the stream type.
	stop(_state_voice)
	_state_voice = play(_state)

func _stop_later(voice_id: int, delay: float) -> void:
	if voice_id < 0:
		return
	get_tree().create_timer(delay, false).timeout.connect(stop.bind(voice_id))

func _on_action_triggered(action: StringName) -> void:
	play(action)
