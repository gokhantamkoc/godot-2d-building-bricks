@tool
class_name BackdropLayer
extends Node2D
## One depth layer of a ParallaxBackdrop. Put the art inside it as normal nodes; `depth` does the rest:
## scroll speed, draw order, size while zooming, haze and blur.
##
## Not built on Parallax2D: that node zooms every layer as much as the game, whatever its depth.
## Inside a layer, order the art by its place in the tree, not by z_index.

## Draw order: layers sit this far behind / in front of the game (z_index 0), plus up to 100 by depth.
const Z_DISTANCE := 100
## Seconds for a foreground layer to turn see-through and back.
const COVER_FADE_TIME := 0.25
## Points around the player that are checked for covering art, times the backdrop's covered_radius.
const COVER_POINTS: Array[Vector2] = [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

## Room (world pixels) around the art for its blur.
const GROUP_MARGIN := 128.0

## The layer is drawn as one picture first; this shader then hazes, blurs and fades that picture.
const SHADER_CODE := "shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 haze : source_color = vec4(0.0);
uniform vec2 blur_radius = vec2(0.0); // in screen UV
const int TAPS = 24;

void fragment() {
	vec4 color = vec4(0.0);
	if (blur_radius.x > 0.0) {
		// Mipmaps smooth the gaps between the taps. The Compatibility renderer has none here and
		// returns the sharp picture instead, so there the taps do all the work.
		float lod = max(log2(blur_radius.x / SCREEN_PIXEL_SIZE.x * 0.3), 0.0);
		for (int i = 0; i < TAPS; i++) {
			float angle = float(i) * 2.399963;
			float reach = sqrt((float(i) + 0.5) / float(TAPS));
			vec2 uv = SCREEN_UV + vec2(cos(angle), sin(angle)) * reach * blur_radius;
			color += textureLod(screen_texture, uv, lod);
		}
		color /= float(TAPS);
	} else {
		color = textureLod(screen_texture, SCREEN_UV, 0.0);
	}
	if (color.a > 0.0001) {
		color.rgb /= color.a;
	}
	color.rgb = mix(color.rgb, haze.rgb, haze.a);
	COLOR *= color;
}"

static var _shader: Shader

## 1 = infinitely far (stays still on screen), 0 = level with the game, below 0 = in front of it.
@export_range(-1.0, 1.0, 0.01) var depth: float = 0.5:
	set(value):
		depth = value
		_ungroup() # it holds the old draw order; the next update makes a new one if needed
		z_index = roundi(-signf(depth) * Z_DISTANCE - depth * 100.0)
## Distance after which the art repeats endlessly, usually the size of its texture. 0 = once.
## Keep the art within one repeat of the layer's origin.
@export var repeat_size: Vector2 = Vector2.ZERO:
	set(value):
		repeat_size = value
		_repeat_times = -1
		_set_repeat_times(2) # a few copies as an editor preview; the game sets what the view needs
## Own movement in pixels per second, for clouds, fog or stars. Use it with repeat_size, or the art
## leaves the screen for good.
@export var drift: Vector2 = Vector2.ZERO

var _home := Vector2.ZERO            # authored position and scale
var _home_scale := Vector2.ONE
var _drifted := Vector2.ZERO
var _repeat_times: int = 0
var _cover_alpha: float = 1.0
var _group: RID                      # draws the layer as one picture, invalid while not needed
var _material: ShaderMaterial

func _ready() -> void:
	depth = depth # a layer left at the default depth needs its draw order too
	_home = position
	_home_scale = scale

func _exit_tree() -> void:
	_ungroup()

## Called by ParallaxBackdrop every frame.
func update_view(backdrop: ParallaxBackdrop, view_center: Vector2, view_size: Vector2, zoom: float, delta: float) -> void:
	var scroll := 1.0 - depth
	var zoom_change := zoom / backdrop.design_zoom
	var own_zoom_change := pow(zoom_change, lerpf(1.0, scroll, backdrop.zoom_depth))
	var cell := repeat_size * _home_scale

	# Where the layer sits from the view centre, before zooming.
	var travel := view_center - backdrop.global_position
	_drifted += drift * delta
	var offset := _home + _drifted - travel * Vector2(scroll, scroll * backdrop.vertical_scroll)
	var copies := 0.0
	for axis in 2:
		if cell[axis] > 0.0:
			_drifted[axis] = fmod(_drifted[axis], cell[axis])
			offset[axis] = -fposmod(-offset[axis], cell[axis])
			copies = maxf(copies, view_size[axis] / (cell[axis] * own_zoom_change * backdrop.design_zoom))
	_set_repeat_times(2 * ceili(copies * 0.5) + 4)

	var shrink := own_zoom_change / zoom_change
	scale = _home_scale * shrink
	global_position = view_center + offset * shrink

	_update_cover(backdrop, delta)
	_update_look(backdrop, view_size)

func _set_repeat_times(times: int) -> void:
	times = times if repeat_size != Vector2.ZERO else 0
	if times != _repeat_times:
		_repeat_times = times
		RenderingServer.canvas_set_item_repeat(get_canvas_item(), repeat_size, times)

# ==============================================================================
# HAZE, BLUR, FADE
# ==============================================================================
func _update_look(backdrop: ParallaxBackdrop, view_size: Vector2) -> void:
	var haze := backdrop.haze_color
	haze.a *= clampf(depth, 0.0, 1.0)
	var blur := backdrop.blur * absf(depth)
	var alpha := backdrop.opacity * _cover_alpha
	# Drawing a layer as one picture costs extra, so only while something needs it.
	if haze.a <= 0.0 and blur <= 0.0 and alpha >= 1.0:
		_ungroup()
		return
	if not _group.is_valid():
		_make_group(backdrop)
	RenderingServer.canvas_item_set_self_modulate(_group, Color(1.0, 1.0, 1.0, alpha))
	_set_parameter(&"haze", haze)
	_set_parameter(&"blur_radius", Vector2(blur, blur) / view_size)

## Slips a canvas item between the backdrop and this layer that draws the layer as one picture, like
## Godot's CanvasGroup node. It cannot be this layer's own canvas item: the art's repeat would then
## repeat the finished picture too and stack it on itself.
func _make_group(backdrop: ParallaxBackdrop) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = _shader
	_group = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_group, backdrop.get_canvas_item())
	RenderingServer.canvas_item_set_canvas_group_mode(_group, RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT,
			GROUP_MARGIN, true, GROUP_MARGIN, true)
	RenderingServer.canvas_item_set_material(_group, _material.get_rid())
	RenderingServer.canvas_item_set_draw_index(_group, get_index())
	# The group takes over the draw order; its content has to stay level with it.
	RenderingServer.canvas_item_set_z_index(_group, z_index)
	RenderingServer.canvas_item_set_z_index(get_canvas_item(), 0)
	RenderingServer.canvas_item_set_parent(get_canvas_item(), _group)

func _ungroup() -> void:
	if not _group.is_valid():
		return
	RenderingServer.canvas_item_set_parent(get_canvas_item(), (get_parent() as CanvasItem).get_canvas_item())
	RenderingServer.canvas_item_set_z_index(get_canvas_item(), z_index)
	RenderingServer.free_rid(_group)
	_group = RID()

func _set_parameter(parameter: StringName, value: Variant) -> void:
	if _material.get_shader_parameter(parameter) != value:
		_material.set_shader_parameter(parameter, value)

# ==============================================================================
# FOREGROUND FADE
# ==============================================================================
func _update_cover(backdrop: ParallaxBackdrop, delta: float) -> void:
	var goal := 1.0
	if depth < 0.0 and backdrop.covered_alpha < 1.0:
		var player := get_tree().get_first_node_in_group(&"player") as Node2D
		if player != null and _covers(player.global_position, backdrop.covered_radius):
			goal = backdrop.covered_alpha
	_cover_alpha = move_toward(_cover_alpha, goal, delta / COVER_FADE_TIME)

## True if a visible pixel of a Sprite2D in this layer is near `point`. Transparent parts do not count.
func _covers(point: Vector2, radius: float) -> bool:
	var to_layer := global_transform.affine_inverse()
	for node in find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.texture == null or not sprite.is_visible_in_tree():
			continue
		var sprite_to_layer := to_layer * sprite.global_transform
		var layer_to_sprite := sprite_to_layer.affine_inverse()
		var center := sprite_to_layer * sprite.get_rect().get_center()
		for cover_point in COVER_POINTS:
			var local := to_layer * (point + cover_point * radius)
			for axis in 2: # the copy of a repeated sprite that is closest to the player
				if repeat_size[axis] > 0.0:
					var half := repeat_size[axis] * 0.5
					local[axis] = center[axis] - half + fposmod(local[axis] - center[axis] + half, repeat_size[axis])
			if sprite.is_pixel_opaque(layer_to_sprite * local):
				return true
	return false
