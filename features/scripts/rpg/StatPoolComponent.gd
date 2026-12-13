class_name StatPoolComponent
extends Node
## A spendable, regenerating resource: mana, energy, stamina, ammo, fuel...
## Lives under `<Body>/Components` (or directly under the entity). One component per stat.
## The player's pools (body in `player_group`) emit SignalBus.player_stat_changed for the HUD.

signal value_changed(stat: StringName, current: float, max_value: float)
signal depleted(stat: StringName)  # reached 0 through spend()

## Name of the resource; HUD bars with the same `stat` show it.
@export var stat: StringName = &"mana"
@export var max_value: float = 100.0:
	set(value):
		max_value = maxf(value, 1.0)
		if is_node_ready():
			current = minf(current, max_value)
			_emit()
@export var start_full: bool = true
## Units regained per second (0 = no regeneration).
@export var regen_per_second: float = 10.0
## Seconds after a spend() before regeneration starts again.
@export var regen_delay: float = 1.0
## Bodies in this group emit SignalBus.player_stat_changed.
@export var player_group: StringName = &"player"

var current: float = 0.0
var is_player: bool = false

var _regen_wait: float = 0.0

func _ready() -> void:
	var entity := get_parent()
	if entity and not entity is Node2D and entity.get_parent():
		entity = entity.get_parent()  # under a Components node
	is_player = entity != null and entity.is_in_group(player_group)
	current = max_value if start_full else 0.0
	_emit.call_deferred()  # after the HUD's _ready

func _physics_process(delta: float) -> void:
	if _regen_wait > 0.0:
		_regen_wait -= delta
		return
	if regen_per_second > 0.0 and current < max_value:
		current = minf(current + regen_per_second * delta, max_value)
		_emit()

func can_spend(amount: float) -> bool:
	return current >= amount

## Spends `amount` if there is enough; returns false (and spends nothing) otherwise.
func spend(amount: float) -> bool:
	if amount < 0.0 or current < amount:
		return false
	current -= amount
	_regen_wait = regen_delay
	_emit()
	if current <= 0.0:
		depleted.emit(stat)
	return true

## Adds up to max_value (potion, pickup). Returns the amount actually restored.
func restore(amount: float) -> float:
	var restored := clampf(amount, 0.0, max_value - current)
	if restored > 0.0:
		current += restored
		_emit()
	return restored

func get_ratio() -> float:
	return current / max_value

func save_state() -> Dictionary:
	return {"current": current, "max_value": max_value}

func load_state(data: Dictionary) -> void:
	current = data.get("current", current)
	max_value = data.get("max_value", max_value)  # emits the signals

func _emit() -> void:
	value_changed.emit(stat, current, max_value)
	if is_player:
		SignalBus.player_stat_changed.emit(stat, current, max_value)
