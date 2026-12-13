extends Node2D
## STATE EYE TEST + BLUEPRINT for StateMachine, State and StateResource (gd-ai-state-machine).
##
## Run this scene (F6). Shapes are drawn by this script only (test art).
##   Player  State nodes: Free (movers_active, so TopDownMover walks and picks idle / walk / dash),
##           Attack (0.25 s, opens the sword), Stunned (0.8 s). on_action: hurt -> stunned.
##   Boss    State nodes, five of them: Idle -> Telegraph -> Charge -> (wall) Dizzy -> Idle,
##           and Roar once below half health. It has no mover: the machine moves it.
##   Grunts  StateResource files shared by all three: rest -> hop -> rest, hurt -> stunned.
## Under each actor: the running state, and in brackets the animation that state_changed asks for.

const HELP := """STATE MACHINE TEST   WASD/arrows move · Space dash · Shift/X attack · 1 stun everyone · R reset
Yellow = stunned or dizzy, orange = attacking. Lure the boss into a wall, then hit it. The walk stops while you attack."""
const SWORD_REACH := 30.0
const RADIUS := {&"Player": 16.0, &"Boss": 30.0}
const COLORS := {&"Player": Color(0.3, 0.6, 1.0), &"Boss": Color(0.7, 0.2, 0.5)}
const STATE_COLORS := {&"stunned": Color(1.0, 0.9, 0.3), &"dizzy": Color(1.0, 0.9, 0.3),
	&"attack": Color(1.0, 0.6, 0.2), &"charge": Color(1.0, 0.5, 0.1), &"telegraph": Color(1.0, 0.75, 0.6),
	&"roar": Color(1.0, 0.2, 0.2)}

@onready var _sword: Hitbox = $Player/Sword
@onready var _actors: Array[Node] = [$Player, $Boss, $Grunt1, $Grunt2, $Grunt3]

var _animations: Dictionary = {}  # actor -> last state_changed, what AnimatedSprite2D would play

func _ready() -> void:
	%Help.text = HELP
	for actor in _actors:
		for component in actor.get_node(^"Components").get_children():
			if component.has_signal(&"state_changed"):
				component.connect(&"state_changed", func(state: StringName) -> void: _animations[actor] = state)
	$Player/Components/TopDownMover.facing_changed.connect(_on_facing_changed)
	_on_facing_changed(Vector2.RIGHT)

func _physics_process(_delta: float) -> void:
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			for actor in _actors:
				_get_machine(actor).change_state(&"dizzy" if actor == $Boss else &"stunned")  # THE CORE CALL
		KEY_R:
			get_tree().reload_current_scene()

func _get_machine(actor: Node) -> StateMachine:
	return actor.get_node(^"Components/StateMachine")

func _on_facing_changed(dir: Vector2) -> void:
	_sword.position = dir.normalized() * SWORD_REACH

# --- Test art only ---
func _draw() -> void:
	for wall: CollisionShape2D in $Walls.get_children():
		draw_rect(wall.transform * wall.shape.get_rect(), Color(0.35, 0.38, 0.45))
	for actor: Node2D in _actors:
		var health := actor.get_node(^"Components/HealthComponent") as HealthComponent
		var state := _get_machine(actor).current_state
		var radius: float = RADIUS.get(actor.name, 13.0)
		var color: Color = COLORS.get(actor.name, Color(0.9, 0.3, 0.3))
		draw_circle(actor.position, radius, Color(0.25, 0.25, 0.25) if health.is_dead else color)
		if STATE_COLORS.has(state):
			draw_arc(actor.position, radius + 5.0, 0.0, TAU, 32, STATE_COLORS[state], 4.0)
		var bar := Rect2(actor.position + Vector2(-20, -radius - 18), Vector2(40, 5))
		draw_rect(bar, Color(0, 0, 0, 0.7))
		bar.size.x *= health.get_health_ratio()
		draw_rect(bar, Color(0.3, 0.9, 0.35))
		draw_string(ThemeDB.fallback_font, actor.position + Vector2(-100, radius + 22),
				"%s (%s)" % [state if state != &"" else &"-", _animations.get(actor, &"-")],
				HORIZONTAL_ALIGNMENT_CENTER, 200, 13)
	if _sword.active:
		draw_circle(_sword.global_position, 20.0, Color(1.0, 0.65, 0.1, 0.55))
