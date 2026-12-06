extends Node
## Test helper: moves its parent toward the player (the "world scroll" of a lane runner) and frees
## it below the screen. A real game does this in its obstacle / collectible scenes.

@export var velocity: Vector2 = Vector2(0, 240)
@export var free_below_y: float = 800.0

func _physics_process(delta: float) -> void:
	var body := get_parent() as Node2D
	body.position += velocity * delta
	if body.global_position.y > free_below_y:
		body.queue_free()
