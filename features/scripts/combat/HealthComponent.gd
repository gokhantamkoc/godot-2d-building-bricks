class_name HealthComponent
extends Node
## Hit points, knockback and death for any CharacterBody2D (player, enemy, NPC).
## Lives under `<Body>/Components` (or directly under the body). A `Hurtbox` on the body forwards hits here.
## The player is recognised by its group (`player_group`): only then are the SignalBus player events emitted.
## Every hit counts. Invulnerability is a buff: add a StatusEffectsComponent (gd-rpg-status-effects).

signal health_changed(current: float, max_value: float)
signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died
signal state_changed(new_state: StringName)   # &"die" (Player.gd plays the "die" animation)
signal action_triggered(action: StringName)   # &"hurt", &"heal" (SoundComponent plays the same names)

enum DeathAction { NOTHING, DISABLE_COLLISIONS, FREE }

@export_group("Health")
@export var max_health: float = 100.0:
	set(value):
		max_health = maxf(value, 1.0)
		if is_node_ready():
			current_health = minf(current_health, max_health)
			_emit_health()
## Bodies in this group emit SignalBus.player_health_changed and SignalBus.player_died.
@export var player_group: StringName = &"player"

@export_group("Knockback")
## 0 = full knockback, 1 = immovable.
@export_range(0.0, 1.0, 0.05) var knockback_resistance: float = 0.0
## How fast the knockback speed fades (px/s²).
@export var knockback_friction: float = 1600.0

@export_group("Hit Feedback")
## Emitted through SignalBus on every hit (JuiceManager reacts). 0 = off.
@export_range(0.0, 1.0, 0.05) var hit_shake_intensity: float = 0.0
@export var hit_shake_duration: float = 0.25
## Real-time seconds of freeze per hit. 0 = off.
@export var hit_hitstop: float = 0.0

@export_group("Death")
@export var death_action: DeathAction = DeathAction.DISABLE_COLLISIONS
## Seconds before the body is freed (DeathAction.FREE); time for the "die" animation and sound.
@export var free_delay: float = 0.6
## Disables sibling components that emit state_changed (movers, AI) so they stop moving
## the body and do not override the "die" animation.
@export var stop_state_drivers_on_death: bool = true
## Side view: a dead body falls with this gravity (px/s²) until it lands, as its mover no longer runs.
## 0 = it stays where it died (top-down).
@export var death_gravity: float = 0.0

var current_health: float
var is_dead: bool = false
var is_player: bool = false
## No damage while true. Set by the StatusEffectsComponent on the same body; give the actor a buff
## instead of writing it.
var invulnerable: bool = false

var _body: CharacterBody2D
var _knockback: Vector2 = Vector2.ZERO

func _ready() -> void:
	_body = get_parent() as CharacterBody2D
	if not _body and get_parent():
		_body = get_parent().get_parent() as CharacterBody2D
	assert(_body != null, "HealthComponent must be a child of a CharacterBody2D or its Components node")
	is_player = _body.is_in_group(player_group)
	current_health = max_health
	_emit_health.call_deferred()  # after the HUD's _ready

func _physics_process(delta: float) -> void:
	if _knockback != Vector2.ZERO:
		_apply_knockback(delta)
	# With the state drivers left running, the mover still applies its own gravity.
	if is_dead and death_gravity > 0.0 and stop_state_drivers_on_death:
		_fall_dead(delta)

## Applies damage unless dead or invulnerable. Returns true if it was applied.
## `knockback` is a velocity in px/s (direction * force); resistance scales it.
func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, source: Node = null) -> bool:
	if is_dead or amount <= 0.0 or invulnerable:
		return false
	current_health = maxf(current_health - amount, 0.0)
	_knockback += knockback * (1.0 - knockback_resistance)
	damaged.emit(amount, source)
	_emit_health()
	if hit_hitstop > 0.0:
		SignalBus.hitstop_requested.emit(hit_hitstop)
	if hit_shake_intensity > 0.0:
		SignalBus.camera_shake_requested.emit(hit_shake_intensity, hit_shake_duration)
	if current_health <= 0.0:
		_die()
	else:
		action_triggered.emit(&"hurt")
	return true

## Restores health up to max_health. Returns the amount actually healed.
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var healed_amount := minf(amount, max_health - current_health)
	if healed_amount <= 0.0:
		return 0.0
	current_health += healed_amount
	healed.emit(healed_amount)
	action_triggered.emit(&"heal")
	_emit_health()
	return healed_amount

## Kills immediately, ignoring invulnerability.
func kill() -> void:
	if is_dead:
		return
	current_health = 0.0
	_emit_health()
	_die()

func get_health_ratio() -> float:
	return current_health / max_health

## A dead actor does not come back when a save is loaded (Saveable).
func is_gone() -> bool:
	return is_dead

func save_state() -> Dictionary:
	return {"health": current_health, "max_health": max_health}

func load_state(data: Dictionary) -> void:
	current_health = data.get("health", current_health)
	max_health = data.get("max_health", max_health)  # emits the signals

func _die() -> void:
	is_dead = true
	if stop_state_drivers_on_death:
		for sibling in get_parent().get_children():
			if sibling != self and sibling.has_signal("state_changed"):
				sibling.process_mode = Node.PROCESS_MODE_DISABLED
	state_changed.emit(&"die")
	died.emit()
	if is_player:
		SignalBus.player_died.emit()
	match death_action:
		DeathAction.DISABLE_COLLISIONS:
			_disable_collisions()
		DeathAction.FREE:
			_disable_collisions()
			if free_delay > 0.0:
				await get_tree().create_timer(free_delay, false).timeout
			if is_instance_valid(_body):
				_body.queue_free()

func _disable_collisions() -> void:
	# Keep collision_mask so a side-view body still lands on the floor.
	_body.set_deferred("collision_layer", 0)
	for child in _body.get_children():
		if child is Hurtbox:
			child.set_deferred("monitorable", false)

func _apply_knockback(delta: float) -> void:
	# Moves the body on its own (no change to velocity), so any mover keeps working.
	var motion := _knockback * delta
	var collision := _body.move_and_collide(motion)
	if collision:
		_knockback = _knockback.slide(collision.get_normal())
		_body.move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	_knockback = _knockback.move_toward(Vector2.ZERO, knockback_friction * delta)

func _fall_dead(delta: float) -> void:
	_body.velocity.x = move_toward(_body.velocity.x, 0.0, knockback_friction * delta)
	_body.velocity.y += death_gravity * delta
	_body.move_and_slide()

func _emit_health() -> void:
	health_changed.emit(current_health, max_health)
	if is_player:
		SignalBus.player_health_changed.emit(current_health, max_health)
