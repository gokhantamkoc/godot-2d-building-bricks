extends Node
## Global music player (Autoload) on the "Music" bus. Keeps playing across scene changes.
##
##   MusicManager.play(preload("res://.../theme.ogg"), 1.5)   # crossfade to a track
##   MusicManager.stop(2.0)
##
## Accepts any AudioStream, so Godot's music resources work directly:
##   - AudioStreamPlaylist     : several tracks in sequence/shuffle
##   - AudioStreamInteractive  : clips with musical transitions -> switch_clip(&"combat")
##   - AudioStreamSynchronized : layered stems -> set_layer_volume(), or driven by tension (below)
##
## Tension: when AudioManager.set_tension() changes, an AudioStreamSynchronized track fades its
## layers in progressively. Layer 0 is the base (always on); layer 1..N-1 join as tension rises.
## Set `tension_drives_layers = false` to control layers yourself.

const BUS := &"Music"

var tension_drives_layers: bool = true

## The track currently playing (null when silent).
var current_stream: AudioStream:
	get:
		var player := _players[_active]
		return player.stream if player.playing else null

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _tension: float = 0.0
var _fade_tween: Tween
var _pitch_tween: Tween
var _layer_tweens: Dictionary = {} # layer index -> Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # music keeps playing (muffled) while paused
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % i
		player.bus = BUS
		add_child(player)
		_players.append(player)
	SignalBus.tension_changed.connect(_on_tension_changed)
	get_tree().scene_changed.connect(set_pitch.bind(1.0, 0.0))

## Crossfades to `stream`. Playing the track that is already playing does nothing. null = stop.
func play(stream: AudioStream, fade: float = 1.0, from_position: float = 0.0) -> void:
	if stream == null:
		stop(fade)
		return
	var current := _players[_active]
	if current.playing and current.stream == stream:
		return

	_kill(_fade_tween)
	var next := _players[1 - _active]
	next.stream = stream
	next.pitch_scale = current.pitch_scale
	next.volume_linear = 0.0 if fade > 0.0 else 1.0
	next.play(from_position)
	_active = 1 - _active
	if tension_drives_layers and stream is AudioStreamSynchronized:
		_apply_tension_layers(0.0)

	if fade <= 0.0:
		current.stop()
		return
	_fade_tween = create_tween().set_parallel()
	_fade_tween.tween_property(next, "volume_linear", 1.0, fade)
	if current.playing:
		_fade_tween.tween_property(current, "volume_linear", 0.0, fade)
		_fade_tween.chain().tween_callback(current.stop)

func stop(fade: float = 1.0) -> void:
	_kill(_fade_tween)
	var current := _players[_active]
	if not current.playing:
		return
	if fade <= 0.0:
		current.stop()
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(current, "volume_linear", 0.0, fade)
	_fade_tween.tween_callback(current.stop)

## Changes speed AND pitch together (music accelerating as danger grows). 1.0 = normal.
## For pitch without speed change use AudioManager.set_bus_pitch(&"Music", ...).
func set_pitch(pitch_scale: float, duration: float = 1.0) -> void:
	_kill(_pitch_tween)
	if duration <= 0.0:
		for player in _players:
			player.pitch_scale = pitch_scale
		return
	_pitch_tween = create_tween().set_parallel()
	for player in _players:
		_pitch_tween.tween_property(player, "pitch_scale", pitch_scale, duration)

## AudioStreamSynchronized only: fades one stem/layer to `linear` volume (0..1).
func set_layer_volume(layer: int, linear: float, duration: float = 1.0) -> void:
	var sync := current_stream as AudioStreamSynchronized
	if sync == null or layer < 0 or layer >= sync.stream_count:
		return
	if _layer_tweens.has(layer):
		_kill(_layer_tweens[layer])
	var from := db_to_linear(sync.get_sync_stream_volume(layer))
	var apply := func(v: float) -> void: sync.set_sync_stream_volume(layer, linear_to_db(maxf(v, 0.0001)))
	if duration <= 0.0:
		apply.call(linear)
		return
	var tween := create_tween()
	tween.tween_method(apply, from, linear, duration)
	_layer_tweens[layer] = tween

## AudioStreamInteractive only: switches to a clip by name, using the transitions set up in the resource.
func switch_clip(clip_name: StringName) -> void:
	var playback := _players[_active].get_stream_playback() as AudioStreamPlaybackInteractive
	if playback:
		playback.switch_to_clip_by_name(clip_name)

func _on_tension_changed(amount: float, duration: float) -> void:
	_tension = amount
	if tension_drives_layers:
		_apply_tension_layers(duration)

func _apply_tension_layers(duration: float) -> void:
	var sync := current_stream as AudioStreamSynchronized
	if sync == null:
		return
	var steps := sync.stream_count - 1
	for layer in range(1, sync.stream_count):
		set_layer_volume(layer, clampf(_tension * steps - (layer - 1), 0.0, 1.0), duration)

func _kill(tween: Tween) -> void:
	if tween and tween.is_valid():
		tween.kill()
