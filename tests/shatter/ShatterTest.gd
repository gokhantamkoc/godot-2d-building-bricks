extends Node2D
## SHATTER EYE TEST + BLUEPRINT for ShatterComponent (splitting art into random pieces, no particles).
##
## Run this scene (F6) and click the art. Every click splits it into a random 2..10 pieces.
## How it is wired (open the scene tree to see it):
##   Rock  Sprite2D > ShatterComponent               target = parent (automatic), top-down rubble that stays
##   Ore   Sprite2D > ShatterComponent               side view: gravity, upward pop, fades out; rotated/scaled on purpose
##   Wall  Node2D entity > Sprite2D, ShatterComponent  free_after_shatter = Wall, impact_focus = small chips at the click
##   Tiles TileMapLayer > ShatterComponent           one component for the whole layer: shatter_tile(layer, cell, impact)
## A game calls the same functions from its mining / damage code, e.g. when a HealthComponent reaches 0.

const HELP := """SHATTER EYE TEST   (left click = split the art at the click point · R = reset)
Rock: top-down rubble (no gravity, pieces stay)      Ore: side view (gravity, pops up, fades out)
Wall: whole entity freed, small chips near the click      Tiles: any TileMapLayer cell, one component per layer"""

@onready var _tiles: TileMapLayer = $Tiles
@onready var _tile_shatter: ShatterComponent = $Tiles/ShatterComponent
@onready var _status: Label = %Status

var _sprite_shatters: Array[ShatterComponent] = []

func _ready() -> void:
	%Help.text = HELP
	_status.text = "Click something."
	# The test paints a strip of the anvil from the atlas; a game paints its level in the editor.
	for x in 10:
		for y in 2:
			_tiles.set_cell(Vector2i(x, y), 0, Vector2i(6 + x, 10 + y))
	for node in find_children("*", "ShatterComponent", true, false):
		var shatter := node as ShatterComponent
		shatter.shattered.connect(_on_shattered.bind(shatter))
		if shatter != _tile_shatter:
			_sprite_shatters.append(shatter)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_R:
		get_tree().reload_current_scene()
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_hit(get_global_mouse_position())

func _hit(at: Vector2) -> void:
	for shatter in _sprite_shatters:
		if not is_instance_valid(shatter): # the Wall entity frees itself (free_after_shatter)
			continue
		var sprite := shatter.target as Sprite2D
		if sprite.is_visible_in_tree() and sprite.get_rect().has_point(sprite.to_local(at)):
			shatter.shatter(at) # THE CORE CALL for sprites
			return
	var cell := _tiles.local_to_map(_tiles.to_local(at))
	if _tiles.get_cell_source_id(cell) != -1:
		_tile_shatter.shatter_tile(_tiles, cell, at) # THE CORE CALL for tiles

func _on_shattered(pieces: Array[Polygon2D], shatter: ShatterComponent) -> void:
	var what := "Tile" if shatter == _tile_shatter else String(shatter.get_parent().name)
	_status.text = "%s split into %d pieces." % [what, pieces.size()]
