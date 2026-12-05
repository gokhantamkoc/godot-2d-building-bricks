class_name ShatterComponent
extends Node2D
## Splits 2D art into 2..N random polygon pieces that fly apart: mining a rock or ore vein, breaking
## a wall, cracking ice. No particles, no physics bodies: each piece is a Polygon2D that shows its own
## slice of the original texture (UV-mapped), so any art works without pre-cut sprites.
##
## Two sources:
##   shatter(impact)                  the `target` Sprite2D / AnimatedSprite2D (current frame, region,
##                                    flip, AtlasTexture all respected). The target is hidden afterwards.
##   shatter_tile(layer, coords, impact)  one cell of a TileMapLayer (atlas tiles); the cell is erased.
## `impact` is a global position (e.g. where the pickaxe hit); pieces fly away from it. Omit it for the centre.
##
## The cut is a Voronoi split of the art's rectangle: `piece_count` random seed points, each piece is the
## area closest to one seed, so you get exactly that many convex shards. impact_focus clusters the seeds
## around the impact point (small chips where it was hit, big chunks further away).
##
## Pieces live in their own node (under pieces_parent), so the target, or the whole entity via
## free_after_shatter, can be freed immediately. They are removed after `lifetime` (0 = rubble stays).

## Emitted after a shatter with the spawned pieces (add your own tweens, shaders, or collisions).
signal shattered(pieces: Array[Polygon2D])
## Emits &"shatter": a sibling SoundComponent plays sounds[&"shatter"], like the animation wiring.
signal action_triggered(action: StringName)

## Art to split. Empty = the parent if it is a Sprite2D / AnimatedSprite2D, else the first such sibling.
@export var target: Node2D
## Hide the target after shattering so the pieces replace it.
@export var hide_target: bool = true
## Optional node freed right after shattering (e.g. the whole Rock entity with its collision).
@export var free_after_shatter: Node
## Where piece nodes are added. Empty = parent of free_after_shatter, else the target's parent.
@export var pieces_parent: Node

@export_group("Pieces")
@export_range(2, 32) var min_pieces: int = 2
@export_range(2, 32) var max_pieces: int = 10
## 0 = pieces evenly spread, 1 = seeds pulled to the impact point (small chips there, big chunks far away).
@export_range(0.0, 1.0) var impact_focus: float = 0.0

@export_group("Motion")
## Speed (px/s) of pieces pushed away from the impact point.
@export var burst_speed: float = 180.0
## Extra upward speed (px/s), for side views where debris pops up before falling. 0 for top-down.
@export var upward_boost: float = 0.0
## Downward acceleration (px/s²). 0 for top-down games, ~900 for side views.
@export var gravity: float = 0.0
## Slows pieces down over time (per second). Top-down rubble slides and stops; 0 = no drag.
@export var damping: float = 3.0
## Maximum spin (rad/s) of each piece, random direction.
@export var spin: float = 6.0
## Seconds before pieces are removed (they fade out over fade_time). 0 = pieces stay as rubble.
@export var lifetime: float = 1.2
@export var fade_time: float = 0.4

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	if target == null:
		target = _find_target()

## Splits `target` at `impact_global` (global position). Returns the pieces (empty if there is no art yet).
func shatter(impact_global: Vector2 = Vector2.INF) -> Array[Polygon2D]:
	if target == null or not target.is_visible_in_tree():
		return []
	var src := _sprite_source(target)
	if src.is_empty():
		return [] # empty art slot: nothing to split yet
	var parent := pieces_parent
	if parent == null:
		parent = free_after_shatter.get_parent() if free_after_shatter else target.get_parent()
	var pieces := _spawn(src.texture, src.region, src.rect, src.flip_h, src.flip_v,
			target.global_transform, impact_global, parent, target)
	if hide_target:
		target.hide()
	_finish(pieces)
	return pieces

## Splits the tile at `coords` of `layer` and erases the cell. Returns the pieces (empty if the cell
## holds no atlas tile). Alternative tiles with flip_h / flip_v are respected; transpose is ignored.
func shatter_tile(layer: TileMapLayer, coords: Vector2i, impact_global: Vector2 = Vector2.INF,
		erase: bool = true) -> Array[Polygon2D]:
	if layer == null or layer.tile_set == null:
		return []
	var source := layer.tile_set.get_source(layer.get_cell_source_id(coords)) as TileSetAtlasSource
	if source == null or source.texture == null:
		return []
	var atlas_coords := layer.get_cell_atlas_coords(coords)
	var alternative := layer.get_cell_alternative_tile(coords)
	var flags := alternative & (TileSetAtlasSource.TRANSFORM_FLIP_H | TileSetAtlasSource.TRANSFORM_FLIP_V | TileSetAtlasSource.TRANSFORM_TRANSPOSE)
	var tile_data := source.get_tile_data(atlas_coords, alternative & ~flags)
	var region := Rect2(source.get_tile_texture_region(atlas_coords))
	var origin := Vector2(tile_data.texture_origin) if tile_data else Vector2.ZERO
	var rect := Rect2(layer.map_to_local(coords) - region.size * 0.5 - origin, region.size)
	var pieces := _spawn(source.texture, region, rect,
			(flags & TileSetAtlasSource.TRANSFORM_FLIP_H) != 0, (flags & TileSetAtlasSource.TRANSFORM_FLIP_V) != 0,
			layer.global_transform, impact_global, pieces_parent if pieces_parent else layer, layer)
	if erase:
		layer.erase_cell(coords)
	_finish(pieces)
	return pieces

func _finish(pieces: Array[Polygon2D]) -> void:
	shattered.emit(pieces)
	action_triggered.emit(&"shatter")
	if free_after_shatter:
		free_after_shatter.queue_free()

func _find_target() -> Node2D:
	if get_parent() is Sprite2D or get_parent() is AnimatedSprite2D:
		return get_parent()
	if get_parent():
		for sibling in get_parent().get_children():
			if sibling is Sprite2D or sibling is AnimatedSprite2D:
				return sibling
	return null

## {texture, region (pixels in texture), rect (local), flip_h, flip_v} of what the sprite draws now.
func _sprite_source(node: Node2D) -> Dictionary:
	var texture: Texture2D
	var region: Rect2
	var rect: Rect2
	if node is Sprite2D:
		var s := node as Sprite2D
		texture = s.texture
		if texture == null:
			return {}
		region = s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, texture.get_size())
		var frame_size := region.size / Vector2(s.hframes, s.vframes)
		region = Rect2(region.position + frame_size * Vector2(s.frame_coords), frame_size)
		rect = s.get_rect()
	elif node is AnimatedSprite2D:
		var a := node as AnimatedSprite2D
		if a.sprite_frames == null or not a.sprite_frames.has_animation(a.animation):
			return {}
		texture = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		if texture == null:
			return {}
		region = Rect2(Vector2.ZERO, texture.get_size())
		rect = Rect2(a.offset - (region.size * 0.5 if a.centered else Vector2.ZERO), region.size)
	else:
		return {}
	if texture is AtlasTexture: # sprite sheets imported as atlases: read from the big texture
		region.position += (texture as AtlasTexture).region.position
		texture = (texture as AtlasTexture).atlas
	return {texture = texture, region = region, rect = rect,
			flip_h = node.get(&"flip_h"), flip_v = node.get(&"flip_v")}

func _spawn(texture: Texture2D, region: Rect2, rect: Rect2, flip_h: bool, flip_v: bool,
		xform: Transform2D, impact_global: Vector2, parent: Node, look_from: CanvasItem) -> Array[Polygon2D]:
	var impact_local := rect.get_center() if impact_global == Vector2.INF else xform.affine_inverse() * impact_global
	var count := _rng.randi_range(mini(min_pieces, max_pieces), maxi(min_pieces, max_pieces))

	var group := ShardGroup.new()
	group.name = "Shards"
	group.top_level = true # pieces use global coordinates; the parent only decides draw order
	group.z_index = look_from.z_index
	if look_from.texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		group.texture_filter = look_from.texture_filter
	group.setup(gravity, damping, lifetime, fade_time)

	var pieces: Array[Polygon2D] = []
	for cell in voronoi_split(rect, count, impact_local, impact_focus, _rng):
		var centroid := _centroid(cell)
		var poly := PackedVector2Array()
		var uv := PackedVector2Array()
		for v: Vector2 in cell:
			poly.append(v - centroid)
			var t := (v - rect.position) / rect.size # 0..1 inside the art
			if flip_h: t.x = 1.0 - t.x
			if flip_v: t.y = 1.0 - t.y
			uv.append(region.position + t * region.size) # Polygon2D UVs are texture pixels
		var piece := Polygon2D.new()
		piece.texture = texture
		piece.polygon = poly
		piece.uv = uv
		piece.transform = xform * Transform2D(0.0, centroid)
		var dir := xform.basis_xform(centroid - impact_local).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT.rotated(_rng.randf() * TAU)
		var velocity := dir * burst_speed * _rng.randf_range(0.6, 1.0) + Vector2.UP * upward_boost * _rng.randf_range(0.7, 1.0)
		group.add_piece(piece, velocity, _rng.randf_range(-spin, spin))
		pieces.append(piece)

	if parent:
		parent.add_child(group)
	else:
		get_tree().current_scene.add_child(group)
	return pieces

## Splits `rect` into `count` convex polygons (Voronoi cells of random seeds). `focus` pulls seeds
## towards a point by up to `focus_strength` (0..1). Usable on its own for custom effects.
static func voronoi_split(rect: Rect2, count: int, focus: Vector2, focus_strength: float,
		rng: RandomNumberGenerator) -> Array[PackedVector2Array]:
	var seeds := PackedVector2Array()
	while seeds.size() < count:
		var p := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		p = p.lerp(focus.clamp(rect.position, rect.end), focus_strength * rng.randf())
		var too_close := false
		for s: Vector2 in seeds:
			too_close = too_close or s.distance_squared_to(p) < 1.0
		if not too_close:
			seeds.append(p)
	var base := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var cells: Array[PackedVector2Array] = []
	for i in count:
		var cell := base
		for j in count:
			if i != j and cell.size() >= 3:
				cell = _clip_to_closer_half(cell, seeds[i], seeds[j])
		if cell.size() >= 3:
			cells.append(cell)
	return cells

## Keeps the part of convex `poly` that is closer to `a` than to `b` (Sutherland-Hodgman, one edge).
static func _clip_to_closer_half(poly: PackedVector2Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var mid := (a + b) * 0.5
	var normal := b - a
	var out := PackedVector2Array()
	for k in poly.size():
		var p := poly[k]
		var q := poly[(k + 1) % poly.size()]
		var dp := (p - mid).dot(normal)
		var dq := (q - mid).dot(normal)
		if dp <= 0.0:
			out.append(p)
		if (dp < 0.0 and dq > 0.0) or (dp > 0.0 and dq < 0.0):
			out.append(p + (q - p) * (dp / (dp - dq)))
	return out

static func _centroid(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for v: Vector2 in poly:
		sum += v
	return sum / poly.size()

## Moves and fades one shatter's pieces; frees itself when they are gone. Lives apart from the
## component so the shattered entity can be freed immediately.
class ShardGroup extends Node2D:
	var _pieces: Array[Polygon2D] = []
	var _velocities := PackedVector2Array()
	var _spins := PackedFloat32Array()
	var _gravity: float
	var _damping: float
	var _lifetime: float
	var _fade_time: float
	var _age: float = 0.0

	func setup(gravity: float, damping: float, lifetime: float, fade_time: float) -> void:
		_gravity = gravity
		_damping = damping
		_lifetime = lifetime
		_fade_time = fade_time

	func add_piece(piece: Polygon2D, velocity: Vector2, spin: float) -> void:
		add_child(piece)
		_pieces.append(piece)
		_velocities.append(velocity)
		_spins.append(spin)

	func _process(delta: float) -> void:
		_age += delta
		var drag := exp(-_damping * delta)
		var moving := false
		for i in _pieces.size():
			_velocities[i] = (_velocities[i] + Vector2.DOWN * _gravity * delta) * drag
			_spins[i] *= drag
			_pieces[i].position += _velocities[i] * delta
			_pieces[i].rotation += _spins[i] * delta
			moving = moving or _velocities[i].length_squared() > 1.0 or absf(_spins[i]) > 0.01
		if _lifetime > 0.0:
			if _fade_time > 0.0:
				modulate.a = clampf((_lifetime - _age) / _fade_time, 0.0, 1.0)
			if _age >= _lifetime:
				queue_free()
		elif not moving:
			set_process(false) # rubble came to rest: stays drawn, costs nothing
