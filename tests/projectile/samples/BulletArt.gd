extends Sprite2D
## Test art: a disc with a tail, so the flight direction shows. A game uses a texture instead.

@export var radius: float = 4.0
@export var color: Color = Color.WHITE

func _draw() -> void:
	draw_line(Vector2(-radius * 3.0, 0.0), Vector2.ZERO, Color(color, 0.5), radius)
	draw_circle(Vector2.ZERO, radius, color)
