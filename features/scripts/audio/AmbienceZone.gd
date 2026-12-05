class_name AmbienceZone
extends Area2D
## The background sound of a place: summer wilderness (crickets, birds), dripping cave, city hum, wind.
##
## When a listener body (group `listener_group`, default "player") enters, the zone fades in its
## looping `bed`, and plays `spot_sounds` now and then at random points inside its shape
## (a bird chirp here, a twig snap there — positional, so they pan left/right).
## Overlapping zones: only the one with the highest Area2D `priority` plays (ties: the last entered),
## and zones crossfade when the listener moves between them.
## Add a CollisionShape2D child (left empty for the developer) to draw the region.
##
## Plays on the "Ambience" bus (routed through SFX), which AudioManager.set_tension() ducks and dulls.

## Looping background. Remember to enable loop on the imported audio file.
@export var bed: AudioStream
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bed_volume_db: float = 0.0
@export var fade_time: float = 2.0
@export var listener_group: StringName = &"player"

@export_group("Spot Sounds")
## Occasional positional one-shots. Tip: an AudioStreamRandomizer with several variations.
@export var spot_sounds: AudioStream
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var spot_volume_db: float = 0.0
@export var spot_interval_min: float = 3.0
@export var spot_interval_max: float = 9.0
@export var spot_max_distance: float = 1200.0

static var _occupied: Array[AmbienceZone] = [] # zones the listener is currently inside, in entry order

var _bed_player: AudioStreamPlayer
var _spot_player: AudioStreamPlayer2D
var _spot_timer: Timer
var _fade_tween: Tween
var _is_active: bool = false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

	_bed_player = AudioStreamPlayer.new()
	_bed_player.name = "BedPlayer"
	_bed_player.bus = &"Ambience"
	_bed_player.stream = bed
	add_child(_bed_player)

	_spot_player = AudioStreamPlayer2D.new()
	_spot_player.name = "SpotPlayer"
	_spot_player.bus = &"Ambience"
	_spot_player.stream = spot_sounds
	_spot_player.volume_db = spot_volume_db
	_spot_player.max_distance = spot_max_distance
	_spot_player.max_polyphony = 4
	add_child(_spot_player)

	_spot_timer = Timer.new()
	_spot_timer.name = "SpotTimer"
	_spot_timer.one_shot = true
	_spot_timer.timeout.connect(_on_spot_timer_timeout)
	add_child(_spot_timer)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	tree_exiting.connect(_on_tree_exiting)

func is_active() -> bool:
	return _is_active

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(listener_group) and not _occupied.has(self):
		_occupied.append(self)
		AmbienceZone._refresh_active_zone()

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group(listener_group) and _occupied.has(self):
		_occupied.erase(self)
		_set_active(false)
		AmbienceZone._refresh_active_zone()

func _on_tree_exiting() -> void:
	_occupied.erase(self)
	_set_active(false)
	AmbienceZone._refresh_active_zone()

static func _refresh_active_zone() -> void:
	var winner: AmbienceZone = null
	for zone in _occupied: # later entries win ties
		if is_instance_valid(zone) and (winner == null or zone.priority >= winner.priority):
			winner = zone
	for zone in _occupied:
		if is_instance_valid(zone):
			zone._set_active(zone == winner)

func _set_active(active: bool) -> void:
	if active == _is_active or not is_inside_tree():
		return
	_is_active = active
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	if active:
		# Pick up streams assigned from code after _ready
		if _bed_player.stream != bed:
			_bed_player.stream = bed
		_spot_player.stream = spot_sounds
		if bed and not _bed_player.playing:
			_bed_player.volume_db = -60.0
			_bed_player.play()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_bed_player, "volume_db", bed_volume_db, fade_time)
		_schedule_spot()
	else:
		_spot_timer.stop()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_bed_player, "volume_db", -60.0, fade_time)
		_fade_tween.tween_callback(_bed_player.stop)

func _schedule_spot() -> void:
	if spot_sounds:
		_spot_timer.start(_rng.randf_range(spot_interval_min, maxf(spot_interval_min, spot_interval_max)))

func _on_spot_timer_timeout() -> void:
	if not _is_active:
		return
	_spot_player.global_position = _random_point_in_zone()
	_spot_player.play()
	_schedule_spot()

func _random_point_in_zone() -> Vector2:
	for child in get_children():
		var shape_node := child as CollisionShape2D
		if shape_node and shape_node.shape:
			var rect := shape_node.shape.get_rect()
			var local := Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y))
			return shape_node.global_transform * local
	return global_position
