class_name PickupMagnet
extends Node
## Collector-side magnet: Pickups (with accept_magnets on) inside `radius` of this body fly to it.
## Lives under `Player/Components` (or directly under the body). Grow `radius` for a magnet power-up.
## Works together with each pickup's own magnet_radius (the larger one wins).

## Pull radius in pixels around the body.
@export var radius: float = 120.0
@export var enabled: bool = true

var body: Node2D

func _ready() -> void:
	body = get_parent() as Node2D
	if not body and get_parent():
		body = get_parent().get_parent() as Node2D
	assert(body != null, "PickupMagnet must be a child of a Node2D body or its Components node")
	add_to_group(&"pickup_magnet")
