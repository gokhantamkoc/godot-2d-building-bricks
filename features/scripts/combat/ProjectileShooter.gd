class_name ProjectileShooter
extends Node
## Fires Projectile scenes from any body: player weapon, enemy, turret, trap. Lives under
## `<Body>/Components` (or directly under the body). One node per weapon.
## Finished projectiles are kept and reused, so rapid fire does not create new nodes.

signal fired(projectile: Projectile)  # every projectile; the same ones come back, so do not connect to them here
signal aim_changed(direction: Vector2)  # rotate a weapon sprite with it
signal ammo_changed(rounds: int, magazine_size: int)
signal reload_started(seconds: float)
signal reload_finished
## &"shoot", &"empty", &"reload_start", &"reload_end", &"charge_start", &"charge_full"
signal action_triggered(action: StringName)

enum AimMode {
	FACING,          ## Where the body faces (facing_changed of its mover).
	MOUSE_OR_STICK,  ## The mouse cursor, or the right stick once it is moved.
	NEAREST_TARGET,  ## The closest target in `target_groups` within `target_range`.
	FIXED,           ## The muzzle's own direction (its +X axis); without a muzzle `default_direction`.
}
enum Trigger {
	INPUT,  ## `fire_action`.
	AUTO,   ## Fires whenever it can; with NEAREST_TARGET only while there is a target.
	CODE,   ## Only press() / release() / fire().
}

## Root must be a Projectile.
@export var projectile_scene: PackedScene
## Where projectiles start. Empty = the body's position.
@export var muzzle: Node2D
## Starts them this far from the muzzle along the aim (px), without skipping a wall in between.
@export var muzzle_distance: float = 0.0
## Only bodies (or hurtboxes) in these groups are hit and targeted. Empty = the projectile's own setting.
@export var target_groups: Array[StringName] = []
## Parent of the projectiles. Empty = the body's parent, so they do not move with the body.
@export var projectile_parent: Node

@export_group("Trigger")
@export var trigger: Trigger = Trigger.INPUT
@export var fire_action: StringName = &"action_secondary"
## Keeps firing while held. Off = one shot (or burst) per press.
@export var hold_to_fire: bool = true
## Off = no shots and no reload by input; a running reload goes on.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if enabled and is_node_ready():
			_emit_ammo()  # weapon switch: the HUD shows this one's magazine

@export_group("Aim")
@export var aim_mode: AimMode = AimMode.FACING
## Aim until the mover, mouse, stick, or a target gives another one.
@export var default_direction: Vector2 = Vector2.RIGHT
@export var target_range: float = 400.0
## NEAREST_TARGET: ignore targets behind walls.
@export var need_line_of_sight: bool = true
@export_flags_2d_physics var sight_mask: int = 1
@export_range(0.05, 0.95, 0.05) var stick_deadzone: float = 0.3
@export var joypad_device: int = 0

@export_group("Fire")
## Shots (or bursts) per second.
@export var fire_rate: float = 4.0
@export_range(1, 64) var projectiles_per_shot: int = 1
## Fan the projectiles of one shot evenly over this angle (360 = a full circle).
@export_range(0.0, 360.0, 1.0) var spread_degrees: float = 0.0
## Random error of every projectile, up to half of this to each side.
@export_range(0.0, 180.0, 0.5) var inaccuracy_degrees: float = 0.0
## Shots in quick succession per trigger pull.
@export_range(1, 50) var burst_count: int = 1
@export var burst_interval: float = 0.08

@export_group("Charge")
## Hold this long for a full charge, release to fire. 0 = off.
@export var charge_time: float = 0.0
## Multipliers at full charge; a tap fires with 1.
@export var charge_damage: float = 3.0
@export var charge_speed: float = 1.5
@export var charge_size: float = 2.0

@export_group("Ammo")
## Every shot spends from the body's StatPoolComponent with this stat (mana, energy, ammo). Empty = free.
@export var cost_stat: StringName = &""
@export var cost_per_shot: float = 1.0
## Shots before a reload. 0 = no magazine.
@export var magazine_size: int = 0
@export var reload_time: float = 1.2
## Reloads by itself when the magazine is empty.
@export var auto_reload: bool = true
## Input action for reloading by hand. Empty = none.
@export var reload_action: StringName = &""
## The player's magazine is sent to the HUD as this stat (a HudStatBar or HudIconBar shows it).
@export var magazine_stat: StringName = &"magazine"
@export var player_group: StringName = &"player"

## Current aim (normalized).
var aim_direction: Vector2 = Vector2.RIGHT
## NEAREST_TARGET: what it aims at, or null.
var target: Hurtbox
var rounds: int = 0
var is_reloading: bool = false
## 0..1
var charge: float = 0.0
var is_charging: bool = false

var _body: Node2D
var _health: HealthComponent
var _pool: Array[Projectile] = []
var _held: bool = false
var _pressed: bool = false  # since the last shot attempt
var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _burst_left: int = 0
var _burst_wait: float = 0.0
var _shot_charge: float = 0.0  # charge of the running burst
var _using_stick: bool = false
var _told_empty: bool = false  # one &"empty" per trigger pull

func _ready() -> void:
	_body = get_parent() as Node2D
	if _body == null and get_parent():
		_body = get_parent().get_parent() as Node2D
	assert(_body != null, "ProjectileShooter must be a child of a Node2D body or of its Components node")
	aim_direction = default_direction.normalized()
	rounds = magazine_size
	for sibling in get_parent().get_children():
		if sibling is HealthComponent:
			_health = sibling
		elif sibling != self and sibling.has_signal(&"facing_changed"):
			sibling.connect(&"facing_changed", _on_facing_changed)
	tree_exiting.connect(_free_pool)
	_emit_ammo.call_deferred()  # after the HUD's _ready
	if aim_mode == AimMode.NEAREST_TARGET and target_groups.is_empty():
		push_warning("ProjectileShooter on '%s' aims at the nearest target but target_groups is empty." % _body.name)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_using_stick = false

func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_update_reload(delta)
	if not _can_act():
		_cancel()
		return
	_update_aim()
	_read_trigger()
	if not _held:
		_told_empty = false
	_update_burst(delta)
	if charge_time > 0.0:
		_update_charge(delta)
	elif _burst_left == 0 and (_pressed or (_held and (hold_to_fire or trigger == Trigger.AUTO))):
		_pressed = false
		if _cooldown <= 0.0:
			_start_shot(0.0)

## Pulls the trigger (Trigger.CODE: AI, cutscenes). It stays pulled until release().
func press() -> void:
	if not _held:
		_held = true
		_pressed = true

func release() -> void:
	_held = false

## Fires one shot or burst now if cooldown, ammo and health allow it. `direction` sets the aim first.
func fire(direction: Vector2 = Vector2.ZERO) -> bool:
	if not _can_act() or _cooldown > 0.0 or _burst_left > 0:
		return false
	if direction != Vector2.ZERO:
		_set_aim(direction)
	return _start_shot(0.0)

## Starts a reload. Returns false if it is full, already running, or there is nothing to load.
func reload() -> bool:
	if magazine_size <= 0 or is_reloading or rounds >= _loadable():
		return false
	is_reloading = true
	_reload_left = reload_time
	_burst_left = 0
	reload_started.emit(reload_time)
	action_triggered.emit(&"reload_start")
	return true

func save_state() -> Dictionary:
	return {"rounds": rounds}

func load_state(data: Dictionary) -> void:
	rounds = clampi(data.get("rounds", rounds), 0, magazine_size)
	_emit_ammo()

func _can_act() -> bool:
	return enabled and not (_health and _health.is_dead)

func _cancel() -> void:
	_burst_left = 0
	_held = false
	_pressed = false
	is_charging = false
	charge = 0.0

# --- Aim ---

func _update_aim() -> void:
	match aim_mode:
		AimMode.FIXED:
			_set_aim(Vector2.RIGHT.rotated(muzzle.global_rotation) if muzzle else default_direction)
		AimMode.MOUSE_OR_STICK:
			var stick := Vector2(Input.get_joy_axis(joypad_device, JOY_AXIS_RIGHT_X),
					Input.get_joy_axis(joypad_device, JOY_AXIS_RIGHT_Y))
			if stick.length() >= stick_deadzone:
				_using_stick = true
				_set_aim(stick)
			elif not _using_stick:
				_set_aim(_body.get_global_mouse_position() - _origin())
		AimMode.NEAREST_TARGET:
			target = _find_target()
			if target:
				_set_aim(target.global_position - _origin())

func _set_aim(direction: Vector2) -> void:
	direction = direction.normalized()
	if direction == Vector2.ZERO or direction.is_equal_approx(aim_direction):
		return
	aim_direction = direction
	aim_changed.emit(aim_direction)

func _on_facing_changed(direction: Vector2) -> void:
	if aim_mode == AimMode.FACING or (aim_mode == AimMode.NEAREST_TARGET and target == null):
		_set_aim(direction)

func _find_target() -> Hurtbox:
	var hidden: Array[RID] = []
	while true:
		var found := Projectile.find_target(get_tree(), target_groups, _origin(), target_range, hidden)
		if found == null or not need_line_of_sight or _can_see(found):
			return found
		hidden.append(found.get_rid())
	return null

func _can_see(hurtbox: Hurtbox) -> bool:
	var ignored: Array[RID] = []
	for body: Node in [_body, hurtbox.body]:
		if body is CollisionObject2D:
			ignored.append(body.get_rid())
	var query := PhysicsRayQueryParameters2D.create(_origin(), hurtbox.global_position, sight_mask)
	while true:
		query.exclude = ignored
		var contact := _body.get_world_2d().direct_space_state.intersect_ray(query)
		if contact.is_empty():
			return true
		if not contact.collider is CharacterBody2D:
			return false
		ignored.append(contact.rid)  # characters do not block the view
	return true

func _origin() -> Vector2:
	return muzzle.global_position if muzzle else _body.global_position

# --- Trigger, burst, charge ---

func _read_trigger() -> void:
	match trigger:
		Trigger.INPUT:
			if Input.is_action_just_pressed(fire_action):
				_pressed = true
			_held = Input.is_action_pressed(fire_action)
			if reload_action != &"" and Input.is_action_just_pressed(reload_action):
				reload()
		Trigger.AUTO:
			_held = aim_mode != AimMode.NEAREST_TARGET or target != null
			_pressed = false

func _update_burst(delta: float) -> void:
	if _burst_left == 0:
		return
	_burst_wait -= delta
	if _burst_wait <= 0.0:
		_burst_wait += burst_interval
		if _shoot(_shot_charge):
			_burst_left = maxi(_burst_left - 1, 0)  # a reload may have ended the burst
		else:
			_burst_left = 0
		_cooldown = 1.0 / maxf(fire_rate, 0.01)  # counts from the last shot of the burst

func _update_charge(delta: float) -> void:
	if not is_charging:
		if (_held or _pressed) and _cooldown <= 0.0 and _burst_left == 0:
			if _has_ammo():
				is_charging = true
				charge = 0.0
				action_triggered.emit(&"charge_start")
			else:
				_dry_fire()
		_pressed = false
		return
	var was_full := charge >= 1.0
	charge = minf(charge + delta / charge_time, 1.0)
	if charge >= 1.0 and not was_full:
		action_triggered.emit(&"charge_full")
	if not _held or (trigger == Trigger.AUTO and charge >= 1.0):
		var power := charge
		is_charging = false
		charge = 0.0
		if _held or trigger != Trigger.AUTO:  # AUTO lets go without a shot when it loses its target
			_start_shot(power)

func _start_shot(power: float) -> bool:
	if not _shoot(power):
		return false
	_cooldown = maxf(_cooldown, -get_physics_process_delta_time()) + 1.0 / maxf(fire_rate, 0.01)
	_shot_charge = power
	_burst_left = 0 if is_reloading else burst_count - 1
	_burst_wait = burst_interval
	return true

func _shoot(power: float) -> bool:
	if not _has_ammo():
		_dry_fire()
		return false
	if projectile_scene == null:
		push_warning("ProjectileShooter on '%s' has no projectile_scene." % _body.name)
		enabled = false
		return false
	var pool := _cost_pool()
	if pool:
		pool.spend(cost_per_shot)
	var full_circle := spread_degrees >= 360.0
	var step := 0.0
	if projectiles_per_shot > 1:
		step = deg_to_rad(spread_degrees) / (projectiles_per_shot if full_circle else projectiles_per_shot - 1)
	var first := 0.0 if full_circle else -step * (projectiles_per_shot - 1) / 2.0
	var error := deg_to_rad(inaccuracy_degrees) / 2.0
	for i in projectiles_per_shot:
		_launch(aim_direction.rotated(first + step * i + randf_range(-error, error)), power)
	action_triggered.emit(&"shoot")
	if magazine_size > 0:
		rounds -= 1
		_emit_ammo()
		if rounds <= 0 and auto_reload:
			reload()
	return true

func _dry_fire() -> void:
	if is_reloading:
		return
	if not _told_empty:
		_told_empty = true
		action_triggered.emit(&"empty")
	if auto_reload:
		reload()

func _launch(direction: Vector2, power: float) -> void:
	var projectile := _take_projectile()
	if projectile == null:
		return
	if not target_groups.is_empty():
		projectile.target_groups = target_groups
	projectile.launch(_origin(), direction, _body, lerpf(1.0, charge_damage, power),
			lerpf(1.0, charge_speed, power), lerpf(1.0, charge_size, power))
	fired.emit(projectile)
	if muzzle_distance > 0.0 and projectile.is_flying:
		projectile.advance(direction * muzzle_distance)

# --- Ammo ---

func _has_ammo() -> bool:
	if magazine_size > 0 and (is_reloading or rounds <= 0):
		return false
	var pool := _cost_pool()
	return pool == null or pool.can_spend(cost_per_shot)

func _cost_pool() -> StatPoolComponent:
	if cost_stat == &"":
		return null
	for sibling in get_parent().get_children():
		if sibling is StatPoolComponent and sibling.stat == cost_stat:
			return sibling
	return null

## Rounds a reload can fill up to: the magazine, or fewer if the stat pool cannot pay for them.
func _loadable() -> int:
	var pool := _cost_pool()
	if pool == null or cost_per_shot <= 0.0:
		return magazine_size
	return mini(magazine_size, floori(pool.current / cost_per_shot))

func _update_reload(delta: float) -> void:
	if not is_reloading or (_health and _health.is_dead):
		return
	_reload_left -= delta
	if _reload_left > 0.0:
		return
	is_reloading = false
	rounds = _loadable()
	_emit_ammo()
	reload_finished.emit()
	action_triggered.emit(&"reload_end")

func _emit_ammo() -> void:
	if magazine_size <= 0 or not enabled:
		return
	ammo_changed.emit(rounds, magazine_size)
	if _body.is_in_group(player_group):
		SignalBus.player_stat_changed.emit(magazine_stat, rounds, magazine_size)

# --- Pool ---

func _take_projectile() -> Projectile:
	while not _pool.is_empty():
		var waiting: Variant = _pool.pop_back()
		if is_instance_valid(waiting):
			return waiting
	var projectile := projectile_scene.instantiate() as Projectile
	if projectile == null:
		push_error("ProjectileShooter on '%s': the root of projectile_scene must be a Projectile." % _body.name)
		enabled = false
		return null
	projectile._recycle = _recycle
	var parent := projectile_parent if projectile_parent else _body.get_parent()
	parent.add_child(projectile)
	return projectile

func _recycle(projectile: Projectile) -> void:
	if is_inside_tree():
		_pool.append(projectile)
	else:
		projectile.queue_free()

## Projectiles in the air fly on after the shooter is gone and then free themselves.
func _free_pool() -> void:
	for projectile in _pool:
		if is_instance_valid(projectile):
			projectile.queue_free()
	_pool.clear()
