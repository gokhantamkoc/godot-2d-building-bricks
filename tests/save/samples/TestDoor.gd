extends StaticBody2D
## A door without any save code: its Saveable lists "is_open" in `properties`, and the setter does the rest.

@export var is_open: bool = false:
	set(value):
		is_open = value
		$CollisionShape2D.set_deferred(&"disabled", is_open)
