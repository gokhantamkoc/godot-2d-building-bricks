class_name CameraRoom
extends Area2D
## Limits the view to a room: while the CameraFollow target is inside, the camera stays within this
## room's rectangle (and uses its zoom), gliding over when the target walks in from another room.
## Add a CollisionShape2D child with a RectangleShape2D (left empty for the developer) over the room.
##
## The camera checks the target's position against the rectangle, so collision layers do not matter.
## Where rooms overlap, the higher Area2D `priority` wins; on a tie the camera stays in the room it is in.

const GROUP := &"camera_rooms"

## Zoom inside this room (2 = twice as close, 0.5 = shows twice as much). 0 = the camera's own zoom.
@export_range(0.0, 8.0, 0.05) var zoom: float = 0.0

func _enter_tree() -> void:
	add_to_group(GROUP)

## The room in world space: the bounding box of its collision shapes. Empty while no shape is assigned.
func get_limits() -> Rect2:
	var limits := Rect2()
	for child in get_children():
		var collision := child as CollisionShape2D
		if collision == null or collision.shape == null:
			continue
		var rect := collision.global_transform * collision.shape.get_rect()
		limits = limits.merge(rect) if limits.has_area() else rect
	return limits

func contains(point: Vector2) -> bool:
	return get_limits().has_point(point)
