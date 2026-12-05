extends Node2D
## INTEGRATION TEST + BLUEPRINT: ShatterComponent + GenericParticles2D.
##
## Run this scene (F6) and click the art. Three ways the two bricks work together (open the scene tree):
##   Rock     Sprite2D > ShatterComponent, DustPuff, Sparks
##              DustPuff: burst_actions = [&"shatter"]   zero code: the shatter's action_triggered fires it
##              Sparks:   called from code at the exact hit point: sparks.burst(hit)
##   Crate    Node2D entity > Sprite2D, ShatterComponent (free_after_shatter = Crate), Explosion, Embers
##              Explosion: burst_actions = [&"shatter"]  its burst copy outlives the freed Crate
##              Embers:   TRAIL template (not emitting); a copy rides on every piece via the `shattered` signal
##   Crystal  Sprite2D > Aura (MAGIC), ShatterComponent, Shards
##              Aura is a child of the art, so it disappears with it; Shards = SPARKS + tint + glow
## A game does the same from its mining / damage code (e.g. when a HealthComponent reaches 0).

const HELP := """SHATTER + PARTICLES INTEGRATION   (left click = break the art at the click point · R = reset)
Rock: dust puff wired by action name (no code) + sparks at the hit point (code)
Crate: explosion survives the freed entity + burning trails on every piece      Crystal: aura goes with the art, glowing shards"""

@onready var _rock_shatter: ShatterComponent = $Rock/ShatterComponent
@onready var _rock_sparks: GenericParticles2D = $Rock/Sparks
@onready var _crate_shatter: ShatterComponent = $Crate/ShatterComponent
@onready var _embers: GenericParticles2D = $Crate/Embers
@onready var _status: Label = %Status

var _shatters: Array[ShatterComponent] = []

func _ready() -> void:
	%Help.text = HELP
	_status.text = "Click something."
	get_viewport().use_hdr_2d = true # glowing crystal shards bloom through the WorldEnvironment
	for node in find_children("*", "ShatterComponent", true, false):
		var shatter := node as ShatterComponent
		shatter.shattered.connect(_on_shattered.bind(shatter))
		_shatters.append(shatter)
	_crate_shatter.shattered.connect(_attach_embers)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_R:
		get_tree().reload_current_scene()
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_hit(get_global_mouse_position())

func _hit(at: Vector2) -> void:
	for shatter in _shatters:
		if not is_instance_valid(shatter): # the Crate entity frees itself (free_after_shatter)
			continue
		var sprite := shatter.target as Sprite2D
		if sprite.is_visible_in_tree() and sprite.get_rect().has_point(sprite.to_local(at)):
			shatter.shatter(at) # DustPuff / Explosion / Shards fire by themselves (burst_actions)
			if shatter == _rock_shatter:
				_rock_sparks.burst(at) # code wiring: sparks exactly where the pickaxe hit
			return

## Every piece gets its own copy of the Embers trail, so flying debris leaves burning streaks.
## The copies live on the pieces, which fade and free themselves.
func _attach_embers(pieces: Array[Polygon2D]) -> void:
	for piece in pieces:
		var trail := _embers.duplicate() as GenericParticles2D
		trail.position = Vector2.ZERO
		trail.emitting = true
		piece.add_child(trail)

func _on_shattered(pieces: Array[Polygon2D], shatter: ShatterComponent) -> void:
	var what := String(shatter.get_parent().name)
	_status.text = "%s split into %d pieces." % [what, pieces.size()]
