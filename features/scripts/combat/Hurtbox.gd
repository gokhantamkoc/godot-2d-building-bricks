class_name Hurtbox
extends Area2D
## The part of a body that can be hit. Place it as a direct child of the body (so it moves with it)
## and give it a CollisionShape2D (shape stays empty for the developer).
## Hitboxes find it through physics layers, then filter by group (the body's or the hurtbox's own groups).
## Every accepted hit is forwarded to the body's HealthComponent.

signal hurt(hitbox: Hitbox, applied: bool)

## Found automatically on the body or under its Components node if left empty.
@export var health_component: HealthComponent

var body: Node2D

func _ready() -> void:
	body = get_parent() as Node2D
	monitoring = false  # only Hitboxes look for overlaps
	monitorable = true
	if health_component == null and body:
		health_component = _find_health(body)
		var components := body.get_node_or_null(^"Components")
		if health_component == null and components:
			health_component = _find_health(components)
	if health_component == null:
		push_warning("Hurtbox on '%s' has no HealthComponent; hits are reported through `hurt` only." % [body.name if body else name])

## True if this hurtbox or its body is in any of `groups`.
func is_in_any_group(groups: Array[StringName]) -> bool:
	for group in groups:
		if is_in_group(group) or (body and body.is_in_group(group)):
			return true
	return false

## Called by Hitbox. Returns true if damage was applied (false while dead or invulnerable).
func receive_hit(hitbox: Hitbox) -> bool:
	var knockback := Vector2.ZERO
	if hitbox.knockback_force > 0.0:
		var from := hitbox.global_position
		var to := body.global_position if body else global_position
		knockback = from.direction_to(to) * hitbox.knockback_force
	var applied := true
	if health_component:
		applied = health_component.take_damage(hitbox.damage, knockback, hitbox.source)
	hurt.emit(hitbox, applied)
	return applied

static func _find_health(parent: Node) -> HealthComponent:
	for child in parent.get_children():
		if child is HealthComponent:
			return child
	return null
