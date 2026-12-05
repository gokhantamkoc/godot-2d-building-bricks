class_name MusicZone
extends Area2D
## Switches the music while the listener is inside (cave theme, boss arena, village, safe room).
## Uses MusicManager, so tracks crossfade and AudioStreamInteractive / Synchronized resources work.
## Add a CollisionShape2D child (left empty for the developer) to draw the region.

@export var music: AudioStream
@export var fade_time: float = 1.5
## When the listener leaves, return to the track that was playing before it entered.
@export var restore_on_exit: bool = true
@export var listener_group: StringName = &"player"

var _previous: AudioStream

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group(listener_group) or music == null:
		return
	if MusicManager.current_stream != music:
		_previous = MusicManager.current_stream
	MusicManager.play(music, fade_time)

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group(listener_group) or not restore_on_exit:
		return
	if MusicManager.current_stream == music:
		MusicManager.play(_previous, fade_time) # null previous = fade to silence
