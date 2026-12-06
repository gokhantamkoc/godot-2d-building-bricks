@tool
extends Node2D
## Test art only: a filled circle (stands in for a sprite in this blueprint).

@export var color: Color = Color.WHITE
@export var radius: float = 16.0

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
