class_name Checkpoint
extends Area2D
## Saves the game when the player touches it (flag, bonfire, save crystal). Loading brings the player back
## to this spot. Put this script on an Area2D with a CollisionShape2D and an AnimatedSprite2D (art slots
## stay empty; "idle" / "active" play if they exist). Add a `Saveable` under it, or the flag is down again
## after a load.

signal activated(body: Node2D)               # became the active checkpoint
signal state_changed(new_state: StringName)  # &"idle" / &"active"
signal action_triggered(action: StringName)  # &"activate" (SoundComponent plays the same name)

const GROUP := &"checkpoint"

@export var player_group: StringName = &"player"
## Where the player stands after loading. Empty = this node's position.
@export var respawn_point: Node2D
## Touching the active checkpoint saves again. Off = only becoming active saves.
@export var save_on_every_touch: bool = true

## The last one touched in this level.
var is_active: bool = false

func _ready() -> void:
	add_to_group(GROUP)
	body_entered.connect(_on_body_entered)
	_show_state()

func save_state() -> Dictionary:
	return {"active": is_active}

func load_state(data: Dictionary) -> void:
	is_active = data.get("active", false)
	_show_state()

## Makes this the active checkpoint and saves (also from code, e.g. an "interact" button).
func activate(body: Node2D) -> void:
	var is_new := not is_active
	if is_new:
		for node in get_tree().get_nodes_in_group(GROUP):
			if node != self:
				node.call(&"deactivate")
		is_active = true
		_show_state()
		action_triggered.emit(&"activate")
		activated.emit(body)
	if is_new or save_on_every_touch:
		SaveManager.save_game(respawn_point.global_position if respawn_point else global_position)

func deactivate() -> void:
	if is_active:
		is_active = false
		_show_state()

func _on_body_entered(body: Node2D) -> void:
	# After a load the player stands right here; that is not a new touch.
	if body.is_in_group(player_group) and not (is_active and SaveManager.just_loaded()):
		activate(body)

func _show_state() -> void:
	var state := &"active" if is_active else &"idle"
	state_changed.emit(state)
	for child in get_children():
		var sprite := child as AnimatedSprite2D
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(state):
			sprite.play(state)
