class_name Pickup
extends Area2D
## A collectible (coin, key, potion, ammo...). Put this script on an Area2D with a CollisionShape2D,
## a Sprite2D / AnimatedSprite2D (art slots stay empty) and optionally a SoundComponent child
## (sounds[&"collect"] plays once on collect; turn its realistic_distance off for pickups).
## On collect it always emits its own `collected` signal (connect any listener in the inspector)
## and SignalBus.item_collected; the built-in effects below are optional and off by default.
## Every game-feel feature (bob, magnet, collect pop, despawn, respawn, drop arc) can be turned off.

signal collected(collector: Node2D, item_id: StringName, amount: int)
signal action_triggered(action: StringName)  # &"collect", &"spawn" (respawn / drop landed), &"despawn"

enum CollectEffect { NONE, POP, FLY_UP }

@export_group("Item")
@export var item_id: StringName = &"coin"
@export var amount: int = 1
## Bodies in this group can collect it (and are pulled by the magnet).
@export var collector_group: StringName = &"player"

@export_group("Effects")
## GameState.add_score on collect (0 = off).
@export var score_value: int = 0
## HealthComponent.heal on the collector (0 = off).
@export var heal_amount: float = 0.0
## StatPoolComponent on the collector with this stat gets restore_amount (empty = off).
@export var restore_stat: StringName = &""
@export var restore_amount: float = 0.0
## Buff or debuff given to the collector's StatusEffectsComponent (empty = off).
@export var status_effect: StatusEffect
## GameState.add_item(item_id, amount): the per-run tally for keys, coins...
@export var add_to_inventory: bool = false

@export_group("Magnet")
## Pull radius of this pickup toward the nearest collector (0 = off).
@export var magnet_radius: float = 0.0
## Also pulled by PickupMagnet nodes on collectors (the larger radius wins).
@export var accept_magnets: bool = true
@export var magnet_acceleration: float = 2000.0
@export var magnet_max_speed: float = 700.0

@export_group("Idle")
## The node that bobs, spins, blinks and pops. Auto: first Sprite2D / AnimatedSprite2D child.
@export var visual: Node2D
## Float up and down by this many pixels (0 = off).
@export var bob_height: float = 4.0
## Bob cycles per second.
@export var bob_speed: float = 1.2
## Degrees per second (0 = off).
@export var spin_speed: float = 0.0

@export_group("Collect Feel")
## POP: grow and fade. FLY_UP: rise and fade. NONE: vanish at once.
## An AnimatedSprite2D "collect" animation also plays if the sprite has one.
@export var collect_effect: CollectEffect = CollectEffect.POP
@export var collect_time: float = 0.25
## Keep the (hidden) node alive until sounds[&"collect"] of a child SoundComponent has finished.
@export var wait_for_sound: bool = true
## Upper limit for that wait; freeing the node then cuts the sound (stops looping or long streams).
@export var max_sound_wait: float = 2.0

@export_group("Lifetime")
## Seconds before it disappears uncollected (0 = never). Counts from landing for drops.
@export var despawn_time: float = 0.0
## Blink during the last seconds before despawning (0 = no blink).
@export var blink_time: float = 2.0
@export var blink_speed: float = 8.0
## Seconds until it comes back at its place after collect (0 = no respawn: freed).
@export var respawn_time: float = 0.0

@export_group("Drop")
## Max throw distance of spawn_drop() / launch() (random 50–100 %).
@export var drop_distance: float = 48.0
## Height of the fake arc in pixels (0 = slides flat).
@export var drop_arc_height: float = 24.0
@export var drop_time: float = 0.45
## Seconds after landing before it can be collected or attracted.
@export var pickup_delay: float = 0.3

var is_collectable: bool = true

var _home: Vector2
var _target: Node2D
var _speed: float = 0.0
var _age: float = 0.0
var _time: float = 0.0
var _delay: float = 0.0
var _drop_t: float = -1.0
var _drop_from: Vector2
var _drop_to: Vector2
var _visual_pos: Vector2
var _visual_scale: Vector2 = Vector2.ONE
var _visual_modulate: Color = Color.WHITE

func _ready() -> void:
	add_to_group(&"pickup")
	if visual == null:
		for child in get_children():
			if child is Sprite2D or child is AnimatedSprite2D:
				visual = child
				break
	if visual:
		_visual_pos = visual.position
		_visual_scale = visual.scale
		_visual_modulate = visual.modulate
	_home = global_position
	_time = randf() * 10.0  # pickups placed side by side do not bob in sync
	body_entered.connect(_on_body_entered)
	_play_animation(&"idle")

func _physics_process(delta: float) -> void:
	_time += delta
	if _drop_t >= 0.0:
		_update_drop(delta)
		return
	if _delay > 0.0:
		_delay -= delta
		if _delay <= 0.0:
			_check_overlaps()
		_update_idle(delta)
		return
	if not is_collectable:
		return
	if despawn_time > 0.0:
		_age += delta
		var remaining := despawn_time - _age
		if remaining <= 0.0:
			_despawn()
			return
		if visual and blink_time > 0.0:
			visual.visible = remaining > blink_time or int(_time * blink_speed * 2.0) % 2 == 0
	_update_magnet(delta)
	_update_idle(delta)

## Collects it for `collector` (also callable from code, e.g. a chest handing out its loot).
func collect(collector: Node2D) -> void:
	if not is_collectable:
		return
	is_collectable = false
	_target = null
	_speed = 0.0
	set_deferred(&"monitoring", false)
	_apply_effects(collector)
	collected.emit(collector, item_id, amount)
	SignalBus.item_collected.emit(item_id, amount)
	action_triggered.emit(&"collect")
	await _play_collect_feel()
	if respawn_time > 0.0:
		await get_tree().create_timer(respawn_time, false).timeout
		_respawn()
	else:
		queue_free()

## Throws the pickup from `from_global` in `direction` (zero = random) with a small arc.
## Collecting and the magnet wait until it has landed plus pickup_delay.
func launch(from_global: Vector2, direction: Vector2 = Vector2.ZERO) -> void:
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT.rotated(randf() * TAU)
	global_position = from_global
	_drop_from = from_global
	_drop_to = from_global + direction.normalized() * drop_distance * randf_range(0.5, 1.0)
	_home = _drop_to
	if drop_time <= 0.0:
		_land()
		return
	_drop_t = 0.0

## Spawns `count` pickups of `scene` under `parent` and throws them out around `at_global`
## (e.g. from HealthComponent.died). Safe to call from physics callbacks.
static func spawn_drop(scene: PackedScene, at_global: Vector2, parent: Node, count: int = 1) -> Array[Pickup]:
	var drops: Array[Pickup] = []
	var start_angle := randf() * TAU
	for i in count:
		var pickup := scene.instantiate() as Pickup
		if pickup == null:
			push_error("Pickup.spawn_drop: scene root has no Pickup script")
			return drops
		var angle := start_angle + TAU * i / count + randf_range(-0.3, 0.3)
		parent.add_child.call_deferred(pickup)
		pickup.launch.call_deferred(at_global, Vector2.RIGHT.rotated(angle))
		drops.append(pickup)
	return drops

## Collected: it does not come back when a save is loaded (Saveable), unless it respawns.
func is_gone() -> bool:
	return not is_collectable and respawn_time <= 0.0

func _update_drop(delta: float) -> void:
	_drop_t += delta / drop_time
	var t := minf(_drop_t, 1.0)
	global_position = _drop_from.lerp(_drop_to, 1.0 - pow(1.0 - t, 2.0))  # ease out
	if visual:
		visual.position = _visual_pos + Vector2(0.0, -4.0 * drop_arc_height * t * (1.0 - t))
	if t >= 1.0:
		_land()

func _land() -> void:
	_drop_t = -1.0
	global_position = _drop_to
	if visual:
		visual.position = _visual_pos
	_delay = pickup_delay
	_age = 0.0
	action_triggered.emit(&"spawn")
	if _delay <= 0.0:
		_check_overlaps()

func _update_idle(delta: float) -> void:
	if visual == null:
		return
	if bob_height > 0.0:
		visual.position = _visual_pos + Vector2(0.0, sin(_time * TAU * bob_speed) * bob_height)
	if spin_speed != 0.0:
		visual.rotation_degrees += spin_speed * delta

func _update_magnet(delta: float) -> void:
	if _target and not is_instance_valid(_target):
		_target = null
	if _target == null:
		_target = _find_magnet_target()
		if _target == null:
			return
	_speed = minf(_speed + magnet_acceleration * delta, magnet_max_speed)
	global_position = global_position.move_toward(_target.global_position, _speed * delta)
	if global_position.distance_to(_target.global_position) < 2.0:
		collect(_target)  # also works while the collision shape slot is still empty

func _find_magnet_target() -> Node2D:
	var best: Node2D = null
	var best_distance := INF
	if magnet_radius > 0.0:
		for node in get_tree().get_nodes_in_group(collector_group):
			var body := node as Node2D
			if body:
				var distance := global_position.distance_to(body.global_position)
				if distance <= magnet_radius and distance < best_distance:
					best = body
					best_distance = distance
	if accept_magnets:
		for node in get_tree().get_nodes_in_group(&"pickup_magnet"):
			var magnet := node as PickupMagnet
			if magnet and magnet.enabled and magnet.body and magnet.body.is_in_group(collector_group):
				var distance := global_position.distance_to(magnet.body.global_position)
				if distance <= magnet.radius and distance < best_distance:
					best = magnet.body
					best_distance = distance
	return best

func _on_body_entered(body: Node2D) -> void:
	if is_collectable and _delay <= 0.0 and _drop_t < 0.0 and body.is_in_group(collector_group):
		collect(body)

func _check_overlaps() -> void:
	for body in get_overlapping_bodies():
		if not is_collectable:
			return
		_on_body_entered(body)

func _apply_effects(collector: Node2D) -> void:
	if score_value != 0:
		GameState.add_score(score_value)
	if heal_amount > 0.0:
		var health := _find_component(collector, func(n: Node) -> bool: return n is HealthComponent) as HealthComponent
		if health:
			health.heal(heal_amount)
	if restore_stat != &"" and restore_amount > 0.0:
		var pool := _find_component(collector, func(n: Node) -> bool:
			return n is StatPoolComponent and n.stat == restore_stat) as StatPoolComponent
		if pool:
			pool.restore(restore_amount)
	if status_effect:
		var effects := StatusEffectsComponent.find_on(collector)
		if effects:
			effects.apply(status_effect)
	if add_to_inventory:
		GameState.add_item(item_id, amount)

func _play_collect_feel() -> void:
	var wait := 0.0
	if visual:
		visual.visible = true
		_play_animation(&"collect")
		if collect_effect == CollectEffect.NONE or collect_time <= 0.0:
			visual.visible = false
		else:
			var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			if collect_effect == CollectEffect.POP:
				tween.tween_property(visual, ^"scale", _visual_scale * 1.6, collect_time)
			else:
				tween.tween_property(visual, ^"position", visual.position + Vector2(0.0, -28.0), collect_time)
			tween.tween_property(visual, ^"modulate:a", 0.0, collect_time)
			wait = collect_time
	if wait_for_sound:
		for child in get_children():
			if child is SoundComponent and child.sounds.has(&"collect"):
				var stream: AudioStream = child.sounds[&"collect"]
				if stream == null:
					continue
				if stream.get(&"loop") == true:
					push_warning("Pickup '%s': the collect sound loops; turn loop off in its import settings (it is cut after max_sound_wait)." % name)
				var length := stream.get_length()
				wait = maxf(wait, minf(length if length > 0.0 else 1.0, max_sound_wait))
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	if visual:
		visual.visible = false

func _respawn() -> void:
	global_position = _home
	_age = 0.0
	if visual:
		visual.position = _visual_pos
		visual.modulate = _visual_modulate
		visual.scale = Vector2.ZERO
		visual.visible = true
		create_tween().tween_property(visual, ^"scale", _visual_scale, 0.2) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_play_animation(&"idle")
	is_collectable = true
	monitoring = true  # bodies already inside are reported again through body_entered
	action_triggered.emit(&"spawn")

func _despawn() -> void:
	is_collectable = false
	set_deferred(&"monitoring", false)
	action_triggered.emit(&"despawn")
	if visual:
		visual.visible = true
		await create_tween().tween_property(visual, ^"modulate:a", 0.0, 0.15).finished
	queue_free()

func _play_animation(anim: StringName) -> void:
	var sprite := visual as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)

static func _find_component(body: Node, matches: Callable) -> Node:
	var components := body.get_node_or_null(^"Components")
	for parent: Node in [body, components]:
		if parent:
			for child in parent.get_children():
				if matches.call(child):
					return child
	return null
