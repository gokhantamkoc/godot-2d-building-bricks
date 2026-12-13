extends Node2D
## COMBAT EYE TEST + BLUEPRINT for HealthComponent + Hitbox + Hurtbox (gd-combat-health, gd-combat-hitbox).
##
## Run this scene (F6). Shapes are drawn by this script only (test art); in a game the art slots stay empty.
## How it is wired (open the scene tree to see it):
##   Player (CharacterBody2D, group "player")
##     Components/TopDownMover, Components/HealthComponent (hit shake + hitstop), Components/SoundComponent
##     Components/StatusEffectsComponent: 0.8 s protection after each hit (enemies have none)
##     Hurtbox   layer 3, forwards hits to the HealthComponent
##     Sword     Hitbox, target_groups ["enemy"], inactive; J opens a 0.15 s attack window (activate_for)
##   Dummy / Brute / Tank (CharacterBody2D, group "enemy"): HealthComponent (death: FREE) + Hurtbox
##     Brute also has a contact Hitbox (always active, target_groups ["player"], re-hit every 0.5 s)
##     Tank has knockback_resistance = 1 (never pushed)
##   Spikes    world Hitbox with empty target_groups: hurts everyone, knock enemies into it
## Layers: hurtboxes sit on layer 3 (mask none); hitboxes scan mask 3. Groups decide who is a target.
## The HUD line listens to SignalBus.player_health_changed, exactly like a game HUD would.

const HELP := """COMBAT TEST   WASD/arrows move · SPACE dash · J sword · H heal player · K kill player · R reset
Hit enemies (red) with the sword, walk into the Brute (contact damage), knock enemies into the spikes."""

const SWORD_REACH := 30.0
const SWORD_TIME := 0.15
const MAX_LOG_LINES := 7

const COLOR_WALL := Color(0.35, 0.37, 0.42)
const COLOR_PLAYER := Color(0.3, 0.6, 1.0)
const COLOR_ENEMY := Color(0.9, 0.3, 0.3)
const COLOR_DEAD := Color(0.25, 0.25, 0.25)
const COLOR_FLASH := Color(1, 1, 1)
const COLOR_HITBOX := Color(1.0, 0.65, 0.1, 0.55)

@onready var _player: CharacterBody2D = $Player
@onready var _player_health: HealthComponent = $Player/Components/HealthComponent
@onready var _mover: TopDownMover = $Player/Components/TopDownMover
@onready var _player_sound: SoundComponent = $Player/Components/SoundComponent
@onready var _sword: Hitbox = $Player/Sword
@onready var _status: Label = %Status
@onready var _log: Label = %Log

var _log_lines: PackedStringArray = []
var _player_hp_text := ""

func _ready() -> void:
	%Help.text = HELP
	_mover.facing_changed.connect(_on_facing_changed)
	_on_facing_changed(Vector2.RIGHT)

	# What a HUD listens to (the player's HealthComponent emits these because its body is in group "player")
	SignalBus.player_health_changed.connect(_on_player_health_changed)
	SignalBus.player_died.connect(_add_log.bind("SignalBus.player_died  (GameState -> game_over)"))

	_sword.hit.connect(func(hurtbox: Hurtbox) -> void: _add_log("Sword hit %s" % hurtbox.body.name))
	for health in _all_healths():
		var body_name := String(health.get_parent().get_parent().name)
		health.damaged.connect(func(amount: float, source: Node) -> void:
			_add_log("%s took %d from %s" % [body_name, amount, source.name if source else "?"]))
		health.died.connect(_add_log.bind("%s died" % body_name))

func _physics_process(_delta: float) -> void:
	queue_redraw()
	var flags := ""
	if _player_health.is_dead:
		flags = "   DEAD (mover disabled, collisions off)"
	elif _player_health.invulnerable:
		flags = "   invulnerable"
	_status.text = "%s%s    sword %s" % [_player_hp_text, flags, "ACTIVE" if _sword.active else "off"]

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_J:
			if not _player_health.is_dead:
				_sword.activate_for(SWORD_TIME)  # THE CORE CALL for attack windows
				_player_sound.play(&"attack")
		KEY_H:
			_player_health.heal(20.0)
		KEY_K:
			_player_health.kill()
		KEY_R:
			get_tree().reload_current_scene()

func _on_facing_changed(dir: Vector2) -> void:
	_sword.position = dir.normalized() * SWORD_REACH
	_sword.rotation = dir.angle()

func _on_player_health_changed(current: float, max_value: float) -> void:
	_player_hp_text = "Player HP %d / %d" % [current, max_value]

func _add_log(line: String) -> void:
	_log_lines.append(line)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines.remove_at(0)
	_log.text = "\n".join(_log_lines)

func _all_healths() -> Array[HealthComponent]:
	var result: Array[HealthComponent] = []
	for body in [_player] + get_tree().get_nodes_in_group(&"enemy"):
		var health := body.get_node_or_null(^"Components/HealthComponent") as HealthComponent
		if health:
			result.append(health)
	return result

# --- Test art only: draw every collision shape and the health bars ---
func _draw() -> void:
	for shape_node: CollisionShape2D in find_children("*", "CollisionShape2D", true, false):
		if shape_node.shape == null:
			continue
		var color := _shape_color(shape_node)
		if color.a <= 0.0:
			continue
		draw_set_transform_matrix(global_transform.affine_inverse() * shape_node.global_transform)
		shape_node.shape.draw(get_canvas_item(), color)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for health in _all_healths():
		var body := health.get_parent().get_parent() as Node2D
		var origin := body.position + Vector2(-20, -32)
		draw_rect(Rect2(origin, Vector2(40, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(origin, Vector2(40 * health.get_health_ratio(), 5)), Color(0.3, 0.9, 0.35))

func _shape_color(shape_node: CollisionShape2D) -> Color:
	var parent := shape_node.get_parent()
	if parent is StaticBody2D:
		return COLOR_WALL
	if parent is Hitbox:
		return COLOR_HITBOX if parent.active else Color.TRANSPARENT
	if parent is CharacterBody2D:
		var health := parent.get_node_or_null(^"Components/HealthComponent") as HealthComponent
		if health and health.is_dead:
			return COLOR_DEAD
		if health and health.invulnerable and int(Time.get_ticks_msec() / 60.0) % 2 == 0:
			return COLOR_FLASH
		return COLOR_PLAYER if parent.is_in_group(&"player") else COLOR_ENEMY
	return Color.TRANSPARENT  # Hurtbox shapes overlap the body; not drawn
