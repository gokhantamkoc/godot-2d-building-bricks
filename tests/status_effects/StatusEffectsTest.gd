extends Node2D
## BUFF EYE TEST + BLUEPRINT for StatusEffectsComponent + StatusEffect (gd-rpg-status-effects).
##
## Run this scene (F6). Shapes are drawn by this script only (test art).
## Every actor has Components/HealthComponent + Components/StatusEffectsComponent. Its buffs come from:
##   starting_effects  Player: hit_protection (AFTER_HITS, 1 hit -> 0.8 s), not shown in the HUD
##                     Boss:   boss_protection (AFTER_HITS, 3 hits -> 2 s)
##                     Guide:  divine (WHILE_ACTIVE, permanent)
##                     Grunt:  none, so every hit counts
##   Pickup            ShieldPotion.status_effect = shield (WHILE_ACTIVE, 5 s)
##   code (a spell)    StatusEffectsComponent.find_on(body).apply(SHIELD)
## A yellow ring marks an invulnerable actor. The shield shows in AdvancedHud's status row.

const HELP := """STATUS EFFECTS TEST   WASD/arrows move · J sword · 1 cast Shield on player · 2 cast Shield on Grunt · 3 remove Divine from Guide
Walk over the green potion for a Shield, stand in the spikes (hit every 0.2 s) to compare · R reset"""

const SHIELD := preload("res://tests/status_effects/samples/shield.tres")
const SWORD_REACH := 30.0

const COLORS := {&"Player": Color(0.3, 0.6, 1.0), &"Grunt": Color(0.9, 0.3, 0.3),
	&"Boss": Color(0.7, 0.2, 0.5), &"Guide": Color(0.5, 0.75, 0.5)}

@onready var _sword: Hitbox = $Player/Sword
@onready var _mover: TopDownMover = $Player/Components/TopDownMover
@onready var _actors: Array[Node2D] = [$Player, $Grunt, $Boss, $Guide]

func _ready() -> void:
	%Help.text = HELP
	_mover.facing_changed.connect(_on_facing_changed)
	_on_facing_changed(Vector2.RIGHT)
	for actor in _actors:
		StatusEffectsComponent.find_on(actor).invulnerability_changed.connect(func(on: bool) -> void:
			%Status.text = "%s: invulnerability_changed(%s)" % [actor.name, on])

func _physics_process(_delta: float) -> void:
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_J:
			_sword.activate_for(0.1)
		KEY_1:
			StatusEffectsComponent.find_on($Player).apply(SHIELD)  # THE CORE CALL
		KEY_2:
			StatusEffectsComponent.find_on($Grunt).apply(SHIELD)
		KEY_3:
			StatusEffectsComponent.find_on($Guide).remove(&"divine")
		KEY_R:
			get_tree().reload_current_scene()

func _on_facing_changed(dir: Vector2) -> void:
	_sword.position = dir.normalized() * SWORD_REACH
	_sword.rotation = dir.angle()

# --- Test art only ---
func _draw() -> void:
	draw_rect(Rect2($Spikes.position - Vector2(90, 18), Vector2(180, 36)), Color(1.0, 0.65, 0.1, 0.55))
	if $ShieldPotion.is_collectable:
		draw_circle($ShieldPotion.position, 10.0, Color(0.4, 0.9, 0.5))
	if _sword.active:
		draw_circle(_sword.global_position, 16.0, Color(1.0, 0.65, 0.1, 0.55))
	for actor in _actors:
		var health := actor.get_node(^"Components/HealthComponent") as HealthComponent
		draw_circle(actor.position, 16.0, Color(0.25, 0.25, 0.25) if health.is_dead else COLORS[actor.name])
		if health.invulnerable:
			draw_arc(actor.position, 23.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.3), 3.0)
		draw_rect(Rect2(actor.position + Vector2(-20, -36), Vector2(40, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(actor.position + Vector2(-20, -36), Vector2(40 * health.get_health_ratio(), 5)), Color(0.3, 0.9, 0.35))
		draw_string(ThemeDB.fallback_font, actor.position + Vector2(-20, 36), actor.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
