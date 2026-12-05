class_name Player
extends CharacterBody2D

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var audio_listener: AudioListener2D = $AudioListener2D

func _ready() -> void:
	# Hear the world from the player, not from the camera centre
	audio_listener.make_current()

	for child in $Components.get_children():
		if child.has_signal("state_changed"):
			child.state_changed.connect(_on_state_changed)
		if child.has_signal("facing_changed"):
			child.facing_changed.connect(_on_facing_changed)
		if child.has_signal("action_triggered"):
			child.action_triggered.connect(_on_action_triggered)

func _on_state_changed(new_state: StringName) -> void:
	if anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation(new_state):
		anim_sprite.play(new_state)

func _on_facing_changed(dir: Vector2) -> void:
	if dir.x != 0:
		anim_sprite.flip_h = dir.x < 0

func _on_action_triggered(action: StringName) -> void:
	if action == &"dash_start":
		SignalBus.sfx_requested.emit(&"dash")
