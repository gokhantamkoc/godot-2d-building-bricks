extends Node2D
## PROJECTILE EYE TEST + BLUEPRINT for ProjectileShooter + Projectile (gd-combat-projectile).
##
## Run this scene (F6). Shapes are drawn by this script and samples/BulletArt.gd only (test art).
## How it is wired (open the scene tree to see it):
##   Player/Components   one ProjectileShooter per weapon; `enabled` picks the one in hand.
##     Gun          magazine 24 + ammo pool 90, inaccuracy      Shotgun    8 pellets in a fan, pierce 1
##     BurstRifle   3 shots per press                           ChargeGun  hold and release, pierce 2
##     Missiles     3 homing rockets, 20 mana, explode          RicochetGun  4 bounces
##     Bow          arrows fall (fall_gravity)                  Grenades   bounce, explode after 1.8 s
##   Turret/Components/ProjectileShooter   AUTO + NEAREST_TARGET, needs line of sight (hide behind the pillar)
##   Trap/ProjectileShooter                AUTO + FIXED, 12 projectiles in a full circle, hurts everyone
## Player and Boss have invulnerability buffs (gd-rpg-status-effects); the grunts take every pellet.
## `test_fire` / `test_reload` are made in _enter_tree. A game adds its buttons in the Input Map.

const HELP := """PROJECTILE TEST   WASD/arrows move · Left mouse / Shift / gamepad X fire · Q reload · right stick aims · R reset
1 Gun  2 Shotgun  3 Burst  4 Charge (hold, release)  5 Missiles (mana)  6 Ricochet  7 Bow  8 Grenades
F aim mode: mouse / nearest / fixed / facing · G refill ammo · Bow and Grenades fall toward the bottom wall"""

const COLOR_WALL := Color(0.35, 0.37, 0.42)
const COLOR_DEAD := Color(0.25, 0.25, 0.25)

@onready var _weapons: Array[ProjectileShooter] = [$Player/Components/Gun, $Player/Components/Shotgun,
	$Player/Components/BurstRifle, $Player/Components/ChargeGun, $Player/Components/Missiles,
	$Player/Components/RicochetGun, $Player/Components/Bow, $Player/Components/Grenades]
@onready var _weapon: ProjectileShooter = _weapons[0]

var _last_action: StringName = &""

func _enter_tree() -> void:
	if InputMap.has_action(&"test_fire"):
		return
	InputMap.add_action(&"test_fire")
	for event in InputMap.action_get_events(&"action_secondary"):
		InputMap.action_add_event(&"test_fire", event)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event(&"test_fire", click)
	InputMap.add_action(&"test_reload")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Q
	InputMap.action_add_event(&"test_reload", key)

func _ready() -> void:
	%Help.text = HELP
	for weapon in _weapons:
		weapon.action_triggered.connect(func(action: StringName) -> void: _last_action = action)

func _physics_process(_delta: float) -> void:
	queue_redraw()
	var in_air := get_children().filter(func(node: Node) -> bool: return node is Projectile and node.is_flying).size()
	var all := get_children().filter(func(node: Node) -> bool: return node is Projectile).size()
	%Status.text = "%s   aim %s   last action: %s%s\nprojectiles in the air %d, nodes %d (the rest wait to be reused)" % [
		_weapon.name, ProjectileShooter.AimMode.keys()[_weapon.aim_mode], _last_action,
		"   RELOADING" if _weapon.is_reloading else "", in_air, all]

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			_weapon.enabled = false
			_weapon = _weapons[key.keycode - KEY_1]
			_weapon.enabled = true  # THE CORE CALL for a weapon switch
		KEY_F:
			for weapon in _weapons:
				weapon.aim_mode = ((weapon.aim_mode + 1) % 4) as ProjectileShooter.AimMode
		KEY_G:
			($Player/Components/Ammo as StatPoolComponent).restore(90.0)
		KEY_R:
			get_tree().reload_current_scene()

# --- Test art only ---
func _draw() -> void:
	for wall: Node2D in $Walls.get_children():
		var size: Vector2 = wall.get_child(0).shape.size
		draw_rect(Rect2(wall.position - size / 2.0, size), COLOR_WALL)
	draw_rect(Rect2($Trap.position - Vector2(12, 12), Vector2(24, 24)), Color(0.8, 0.4, 0.5))
	var muzzle := ($Player as Node2D).position
	draw_line(muzzle, muzzle + _weapon.aim_direction * 30.0, Color(1, 1, 1, 0.7), 3.0)
	if _weapon.is_charging:
		draw_arc(muzzle, 30.0, -PI / 2.0, -PI / 2.0 + TAU * _weapon.charge, 32, Color(0.8, 0.5, 1.0), 4.0)
	for actor: Node2D in [$Player, $Grunt, $Grunt2, $Boss, $Turret]:
		var health := actor.get_node(^"Components/HealthComponent") as HealthComponent
		var color := Color(0.3, 0.6, 1.0) if actor == $Player else Color(0.9, 0.3, 0.3)
		draw_circle(actor.position, 16.0, COLOR_DEAD if health.is_dead else color)
		if health.invulnerable:
			draw_arc(actor.position, 23.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.3), 3.0)
		draw_rect(Rect2(actor.position + Vector2(-20, -36), Vector2(40, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(actor.position + Vector2(-20, -36), Vector2(40 * health.get_health_ratio(), 5)), Color(0.3, 0.9, 0.35))
		draw_string(ThemeDB.fallback_font, actor.position + Vector2(-20, 36), actor.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
