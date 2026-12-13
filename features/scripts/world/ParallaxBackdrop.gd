class_name ParallaxBackdrop
extends Node2D
## Layered 2D depth behind (and in front of) the game, from a far sky to leaves close to the camera.
##
## Add one BackdropLayer child per depth and put normal art (Sprite2D, particles, ...) inside it.
## Place this node where the camera's centre is when the level starts: with the camera there, the game
## shows the layers exactly as the editor does. Leave its scale and rotation alone.
##
## It reads the view itself, so it needs no wiring: any Camera2D, its zoom, limits and JuiceManager's
## shake are followed. Several backdrops can share a level; swap them with fade_in() and fade_out().
## A backdrop hidden in the inspector waits for its fade_in().

## The camera zoom the art was made for. At this zoom every layer has its authored size.
@export_range(0.05, 16.0, 0.05) var design_zoom: float = 1.0
## 1 = far layers change size less than the game when the camera zooms (real depth), 0 = all zoom alike.
@export_range(0.0, 1.0, 0.05) var zoom_depth: float = 1.0
## How much layers scroll up and down compared to left and right. 0 = not at all, for art that is not
## tall enough for the level.
@export_range(0.0, 1.0, 0.05) var vertical_scroll: float = 1.0

@export_group("Depth Look")
## Colour that far layers fade towards. Its alpha is the strength at depth 1, alpha 0 = off.
@export var haze_color: Color = Color(0.72, 0.82, 0.95, 0.0)
## Blur radius (screen pixels) at depth 1 and -1, less for layers closer to the game. 0 = off.
@export_range(0.0, 32.0, 0.5) var blur: float = 0.0

@export_group("Foreground Fade")
## How visible a layer in front of the game stays while its art covers the player. 1 = off.
@export_range(0.0, 1.0, 0.05) var covered_alpha: float = 1.0
## Size (world pixels) around the player's position that has to stay visible.
@export var covered_radius: float = 24.0

## Current fade, 0 = invisible. Read-only; use fade_in() and fade_out().
var opacity: float = 1.0

var _tween: Tween

func _ready() -> void:
	# After the camera and JuiceManager, so layers never lag a frame behind the view.
	process_priority = 100
	# Placed every frame from the final view; interpolating them again would make them swim.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_update_layers(delta)

# ==============================================================================
# PUBLIC API
# ==============================================================================
## Shows the backdrop over `time` seconds. To swap backdrops, call fade_out() on the old one as well.
func fade_in(time: float = 1.0) -> void:
	if not visible:
		opacity = 0.0
		show()
	_fade_to(1.0, time, Tween.EASE_OUT)
	_update_layers(0.0)

## Hides the backdrop over `time` seconds.
func fade_out(time: float = 1.0) -> void:
	if visible:
		_fade_to(0.0, time, Tween.EASE_IN)
		_tween.tween_callback(hide)

# ==============================================================================
# INTERNALS
# ==============================================================================
## The new backdrop appears early (EASE_OUT) and the old one leaves late (EASE_IN), so the empty
## background never shines through halfway a swap.
func _fade_to(goal: float, time: float, easing: Tween.EaseType) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"opacity", goal, time).set_trans(Tween.TRANS_CUBIC).set_ease(easing)

func _update_layers(delta: float) -> void:
	# The canvas transform is what is really drawn: camera position, offset, limits, zoom and shake.
	var canvas := get_viewport().get_canvas_transform()
	var view_size := get_viewport_rect().size
	var view_center := canvas.affine_inverse() * (view_size * 0.5)
	for child in get_children():
		var layer := child as BackdropLayer
		if layer != null:
			layer.update_view(self, view_center, view_size, canvas.get_scale().x, delta)
