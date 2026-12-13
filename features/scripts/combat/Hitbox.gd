class_name Hitbox
extends Area2D
## An Area2D that deals damage to overlapping Hurtboxes. Give it a CollisionShape2D (shape stays empty).
## Filtering: physics layers first (collision_mask must include the hurtboxes' layer), then groups
## (`target_groups`). It never hits a hurtbox on its own `source` body.
## Contact damage (spikes, enemy bodies): leave `active` on. Attack windows (sword swing):
## turn `active` on and off from code, an AnimationPlayer track, or `activate_for()`.

signal hit(hurtbox: Hurtbox)

@export var damage: float = 10.0
## Knockback speed (px/s) pushed away from this hitbox's position.
@export var knockback_force: float = 250.0
## Only hurtboxes whose body (or the hurtbox itself) is in one of these groups are hit.
## Empty = hit every hurtbox except the source's own.
@export var target_groups: Array[StringName] = []
## Off = deals no damage (monitoring stops).
@export var active: bool = true:
	set(value):
		if active == value:
			return
		active = value
		_hit_times.clear()
		set_deferred(&"monitoring", active)
## Seconds before the same hurtbox can be hit again while it stays inside.
## 0 = once per activation (one sword swing hits each target once).
@export var rehit_delay: float = 0.5

## The attacker (excluded from hits, passed to HealthComponent.damaged). Defaults to the parent.
var source: Node

var _hit_times: Dictionary = {}  # hurtbox instance id -> clock time of the last applied hit
var _clock: float = 0.0
var _window_id: int = 0

func _ready() -> void:
	if source == null:
		source = get_parent()
	monitoring = active

func _physics_process(delta: float) -> void:
	_clock += delta
	if not active or not monitoring:
		return
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or not hurtbox.monitorable or not _can_hit(hurtbox):
			continue
		var id := hurtbox.get_instance_id()
		if _hit_times.has(id) and (rehit_delay <= 0.0 or _clock - _hit_times[id] < rehit_delay):
			continue
		if hurtbox.receive_hit(self):
			_hit_times[id] = _clock
			hit.emit(hurtbox)

## Turns the hitbox on for `seconds` (game time), then off. A new call restarts the window.
func activate_for(seconds: float) -> void:
	_window_id += 1
	var my_window := _window_id
	active = false
	active = true
	await get_tree().create_timer(seconds, false, true).timeout
	if my_window == _window_id:
		active = false

## Push for a target at `target_position`: away from this hitbox.
func get_knockback(target_position: Vector2) -> Vector2:
	return global_position.direction_to(target_position) * knockback_force

func _can_hit(hurtbox: Hurtbox) -> bool:
	if source and hurtbox.body == source:
		return false
	return target_groups.is_empty() or hurtbox.is_in_any_group(target_groups)
