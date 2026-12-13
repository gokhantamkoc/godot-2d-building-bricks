class_name Projectile
extends Hitbox
## A bullet, arrow, rocket, grenade or magic bolt: a Hitbox that flies. Make one scene per projectile
## type (Area2D with this script, a sprite, a CollisionShape2D; the slots stay empty) and give it to a
## ProjectileShooter, which launches and reuses the copies. Without a shape it flies as a thin ray.
##
## Every frame it sweeps its whole path, so fast projectiles never skip a thin wall or a small target.
## Walls are bodies on `wall_mask`. Character bodies are never walls: they are hit through their Hurtbox.

signal action_triggered(action: StringName)  # &"hit", &"impact" (wall), &"bounce", &"explode", &"expire"
signal wall_hit(collider: Object, at: Vector2, normal: Vector2)  # also on every bounce

const THIN_RADIUS := 1.0  # stands in for an empty shape slot
const TARGET_SEARCH_INTERVAL := 0.15
const MAX_HITS_PER_FRAME := 32

@export_group("Flight")
## px/s.
@export var speed: float = 600.0
## Seconds until it ends by itself (fuse time of a grenade).
@export var lifetime: float = 2.0
## Pulls it down (px/s²): arrows, grenades. 0 = flies straight.
@export var fall_gravity: float = 0.0
## Turns the projectile to its flight direction (art faces right).
@export var rotate_to_flight: bool = true

@export_group("Homing")
## Turns toward the nearest target in `target_groups` this fast (degrees per second). 0 = off.
@export var homing_turn_rate: float = 0.0
@export var homing_range: float = 400.0

@export_group("Walls")
## Physics layers that stop it. 0 = flies through everything.
@export_flags_2d_physics var wall_mask: int = 1
## Wall bounces before it ends on one. -1 = endless (until `lifetime`).
@export_range(-1, 50) var bounces: int = 0
## Share of the speed kept on each bounce.
@export_range(0.0, 1.0, 0.05) var bounce_keep: float = 1.0

@export_group("Impact")
## Targets it passes through before it ends on one.
@export_range(0, 50) var pierce: int = 0
## Ends with an explosion that deals `damage` to everyone within this radius (px). 0 = off.
@export var explosion_radius: float = 0.0
## Seconds it stays where it ended, for the "impact" animation and a fading trail.
@export var linger_time: float = 0.0

var velocity: Vector2 = Vector2.ZERO
## False once it has ended (also while it lingers or waits in the shooter's pool).
var is_flying: bool = false

## Set by the ProjectileShooter to take it back when it ends. Not set = it frees itself.
var _recycle: Callable
var _base_damage: float
var _base_scale: Vector2
var _time_left: float = 0.0
var _bounces_left: int = 0
var _pierce_left: int = 0
var _exploding: bool = false
var _target: Hurtbox
var _search_wait: float = 0.0
var _cast := PhysicsShapeQueryParameters2D.new()
var _shape_node: CollisionShape2D
var _trails: Array[GPUParticles2D] = []  # child particles that emit by themselves (not bursts)
var _ignored_targets: Array[RID] = []  # already hit, or not a target
var _ignored_walls: Array[RID] = []  # the source and character bodies

func _validate_property(property: Dictionary) -> void:
	if property.name in [&"active", &"rehit_delay"]:
		property.usage = PROPERTY_USAGE_NONE  # attack windows are for melee hitboxes

func _ready() -> void:
	# The sweep below replaces the overlap checks of Hitbox.
	monitoring = false
	monitorable = false
	_base_damage = damage
	_base_scale = scale
	for child in get_children():
		if child is CollisionShape2D and _shape_node == null:
			_shape_node = child
		elif child is GPUParticles2D and child.emitting:
			_trails.append(child)
	if _shape_node and _shape_node.shape:
		_cast.shape = _shape_node.shape
		_shape_node.disabled = true  # only the sweep uses it; the physics server need not track it
	else:
		var thin := CircleShape2D.new()
		thin.radius = THIN_RADIUS
		_cast.shape = thin
	set_physics_process(false)

## Starts the flight at `from` along `direction`. It must be inside the tree.
## `shooter_body` is never hit. The multipliers come from a charged shot.
func launch(from: Vector2, direction: Vector2, shooter_body: Node = null, damage_scale: float = 1.0,
		speed_scale: float = 1.0, size_scale: float = 1.0) -> void:
	source = shooter_body
	damage = _base_damage * damage_scale
	scale = _base_scale * size_scale
	velocity = direction.normalized() * speed * speed_scale
	global_position = from
	reset_physics_interpolation()
	_time_left = lifetime
	_bounces_left = bounces
	_pierce_left = pierce
	_target = null
	_search_wait = 0.0
	_ignored_targets.clear()
	_ignored_walls.clear()
	if source is CollisionObject2D:
		_ignored_walls.append(source.get_rid())
	is_flying = true
	_face_flight()
	_show_art(true)
	show()
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		_end(&"expire")
		return
	if homing_turn_rate > 0.0:
		_steer(delta)
	velocity.y += fall_gravity * delta
	advance(velocity * delta)
	if is_flying:
		_face_flight()

## Moves by `motion`, hitting everything on the way.
func advance(motion: Vector2) -> void:
	_forget_freed_source()
	var start := global_position
	var wall := _sweep_walls(start, motion)
	var reach: float = wall.reach if wall else 1.0
	if not _hit_targets(start, motion * reach):
		return  # ended on a target
	if wall:
		global_position = start + motion * wall.safe
		_hit_wall(wall)
	else:
		global_position = start + motion

func get_knockback(target_position: Vector2) -> Vector2:
	if _exploding or velocity == Vector2.ZERO:
		return super(target_position)
	return velocity.normalized() * knockback_force  # along the flight, also for grazing hits

## Ends it now (explodes if it can): remote-controlled bombs, clearing the screen.
func detonate() -> void:
	if is_flying:
		_end(&"expire")

## Nearest hittable Hurtbox of `groups` within `max_range`; null if there is none.
static func find_target(tree: SceneTree, groups: Array[StringName], from: Vector2, max_range: float,
		ignored: Array[RID] = []) -> Hurtbox:
	var best: Hurtbox = null
	var best_distance := max_range
	for group in groups:
		for node in tree.get_nodes_in_group(group):
			var hurtbox := node as Hurtbox
			if hurtbox == null:
				for child in node.get_children():
					if child is Hurtbox:
						hurtbox = child
						break
			if hurtbox == null or not hurtbox.monitorable or hurtbox.get_rid() in ignored:
				continue
			var distance := from.distance_to(hurtbox.global_position)
			if distance <= best_distance:
				best = hurtbox
				best_distance = distance
	return best

func _steer(delta: float) -> void:
	_search_wait -= delta
	if not is_instance_valid(_target) or not _target.monitorable or _target.get_rid() in _ignored_targets:
		_target = null
	if _target == null and _search_wait <= 0.0:
		_search_wait = TARGET_SEARCH_INTERVAL
		_target = find_target(get_tree(), target_groups, global_position, homing_range, _ignored_targets)
	if _target:
		var wanted := velocity.angle_to(global_position.direction_to(_target.global_position))
		var max_turn := deg_to_rad(homing_turn_rate) * delta
		velocity = velocity.rotated(clampf(wanted, -max_turn, max_turn))

## First wall along `motion`: {safe, reach (0..1 of the motion), normal, collider}, or empty.
func _sweep_walls(start: Vector2, motion: Vector2) -> Dictionary:
	if wall_mask == 0:
		return {}
	var space := get_world_2d().direct_space_state
	for i in MAX_HITS_PER_FRAME:
		_prepare_cast(start, motion, wall_mask, false, _ignored_walls)
		var fractions := space.cast_motion(_cast)
		if fractions[1] >= 1.0:
			return {}
		_prepare_cast(start + motion * fractions[1], Vector2.ZERO, wall_mask, false, _ignored_walls)
		var contact := space.get_rest_info(_cast)
		if contact.is_empty():
			return {}
		var collider := instance_from_id(contact.collider_id)
		if collider is CharacterBody2D:
			_ignored_walls.append(contact.rid)
			continue
		return {safe = fractions[0], reach = fractions[1], normal = contact.normal, at = contact.point, collider = collider}
	return {}

## Hits the targets along `motion` in order. Returns false if the projectile ended on one.
func _hit_targets(start: Vector2, motion: Vector2) -> bool:
	if collision_mask == 0:
		return true
	var space := get_world_2d().direct_space_state
	for i in MAX_HITS_PER_FRAME:
		_prepare_cast(start, motion, collision_mask, true, _ignored_targets)
		var fractions := space.cast_motion(_cast)
		if fractions[1] >= 1.0:
			return true
		global_position = start + motion * fractions[1]
		_prepare_cast(global_position, Vector2.ZERO, collision_mask, true, _ignored_targets)
		var touched := space.intersect_shape(_cast, MAX_HITS_PER_FRAME)
		if touched.is_empty():
			return true
		for contact in touched:
			_ignored_targets.append(contact.rid)
			var hurtbox := contact.collider as Hurtbox
			if hurtbox == null or not hurtbox.monitorable or not _can_hit(hurtbox):
				continue
			if _pierce_left <= 0 and explosion_radius > 0.0:
				_end(&"hit")  # the explosion deals the damage
				return false
			_damage(hurtbox)
			if _pierce_left <= 0:
				_end(&"hit")
				return false
			_pierce_left -= 1
			action_triggered.emit(&"hit")
			if not is_flying:
				return false  # ended by a listener
	return true

func _prepare_cast(at: Vector2, motion: Vector2, mask: int, areas: bool, ignored: Array[RID]) -> void:
	var xform := _shape_node.global_transform if _shape_node else global_transform
	xform.origin += at - global_position
	_cast.transform = xform
	_cast.motion = motion
	_cast.margin = 0.5 if motion == Vector2.ZERO else 0.0  # the touch test must find what the sweep found
	_cast.collision_mask = mask
	_cast.collide_with_areas = areas
	_cast.collide_with_bodies = not areas
	_cast.exclude = ignored

func _hit_wall(wall: Dictionary) -> void:
	var normal: Vector2 = wall.normal
	wall_hit.emit(wall.collider, wall.at, normal)
	if not is_flying:
		return
	if _bounces_left == 0 or normal == Vector2.ZERO:
		_end(&"impact")
		return
	global_position += normal * 0.5
	if velocity.dot(normal) >= 0.0:
		return  # already moving away from it
	if _bounces_left > 0:
		_bounces_left -= 1
	velocity = velocity.bounce(normal) * bounce_keep
	_ignored_targets.clear()  # a ricochet can hit the same target again
	action_triggered.emit(&"bounce")

func _damage(hurtbox: Hurtbox) -> void:
	if hurtbox.receive_hit(self):
		hit.emit(hurtbox)

func _forget_freed_source() -> void:
	if not is_instance_valid(source):
		source = null  # the shooter died while this was in the air

func _explode() -> void:
	_forget_freed_source()
	_exploding = true
	var blast := CircleShape2D.new()
	blast.radius = explosion_radius * scale.x / _base_scale.x
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = blast
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for contact in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var hurtbox := contact.collider as Hurtbox
		if hurtbox and hurtbox.monitorable and _can_hit(hurtbox):
			_damage(hurtbox)
	_exploding = false

func _end(action: StringName) -> void:
	is_flying = false
	set_physics_process(false)
	if explosion_radius > 0.0:
		_explode()
		action = &"explode"
	action_triggered.emit(action)
	_show_art(false)
	if linger_time > 0.0:
		await get_tree().create_timer(linger_time, false, true).timeout
	hide()
	if _recycle.is_valid():
		_recycle.call(self)
	else:
		queue_free()

## Flight art on, or swapped for the "impact" animation (hidden if there is none). Particles are
## stopped, not hidden, so a trail can fade out.
func _show_art(flying: bool) -> void:
	for child in get_children():
		var animated := child as AnimatedSprite2D
		if animated and animated.sprite_frames:
			var animation := &"fly" if flying else &"impact"
			var has_it := animated.sprite_frames.has_animation(animation)
			animated.visible = flying or has_it
			if has_it:
				animated.play(animation)
		elif child is Sprite2D:
			child.visible = flying
	for trail in _trails:
		if flying:
			trail.restart()
		else:
			trail.emitting = false

func _face_flight() -> void:
	if rotate_to_flight and velocity != Vector2.ZERO:
		global_rotation = velocity.angle()
