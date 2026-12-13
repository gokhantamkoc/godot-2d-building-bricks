class_name StatusEffectsComponent
extends Node
## Runs buffs and debuffs (StatusEffect resources) on any actor: player, enemy, NPC.
## Lives under `<Body>/Components` (or directly under the body). Effects come from `starting_effects`,
## a Pickup (`status_effect`), or code: StatusEffectsComponent.find_on(body).apply(effect).
## The player's effects emit SignalBus.status_applied / status_removed for the HUD.

signal effect_applied(effect: StatusEffect, stacks: int)  # also when refreshed
signal effect_removed(effect: StatusEffect)
signal invulnerability_changed(invulnerable: bool)  # blink the sprite, show a shield

## Given to the actor when it enters the game.
@export var starting_effects: Array[StatusEffect] = []
## Bodies in this group emit SignalBus.status_applied / status_removed.
@export var player_group: StringName = &"player"

class ActiveEffect:
	var effect: StatusEffect
	var stacks: int = 1
	var time_left: float = 0.0  # 0 = permanent
	var hits: int = 0  # AFTER_HITS: hits since the last protection
	var protection_left: float = 0.0  # AFTER_HITS: seconds of protection left

var is_player: bool = false

var _active: Dictionary[StringName, ActiveEffect] = {}
var _health: HealthComponent
var _invulnerable: bool = false
var _was_loaded: bool = false  # a save was loaded: it already contains the starting effects

## The StatusEffectsComponent of `body` (under its Components node or directly under it), or null.
static func find_on(body: Node) -> StatusEffectsComponent:
	for parent: Node in [body.get_node_or_null(^"Components"), body]:
		if parent:
			for child in parent.get_children():
				# Not `child is StatusEffectsComponent`: a script that tests for its own class can crash
				# Godot 4.6.1 while the game closes.
				if child.has_signal(&"invulnerability_changed"):
					return child
	return null

func _ready() -> void:
	var body := get_parent()
	if body and not body is Node2D and body.get_parent():
		body = body.get_parent()  # under a Components node
	is_player = body != null and body.is_in_group(player_group)
	for sibling in get_parent().get_children():
		if sibling is HealthComponent:
			_health = sibling
			_health.damaged.connect(_on_damaged)
			_health.died.connect(clear)
			break
	_apply_starting_effects.call_deferred()  # after the HUD's _ready

func _physics_process(delta: float) -> void:
	for id: StringName in _active.keys():
		var entry: ActiveEffect = _active.get(id)
		if entry == null:
			continue  # removed by a listener during this loop
		entry.protection_left = maxf(entry.protection_left - delta, 0.0)
		if entry.time_left > 0.0:
			entry.time_left -= delta
			if entry.time_left <= 0.0:
				remove(id)
	_update_invulnerability()

## Gives the effect to this actor. `duration` overrides the effect's own (0 = permanent).
## Already active: adds a stack and keeps the longer of the two times.
func apply(effect: StatusEffect, duration: float = -1.0) -> void:
	if effect == null or effect.id == &"":
		push_warning("StatusEffectsComponent: the StatusEffect is empty or has no id.")
		return
	if _health and _health.is_dead:
		return
	var seconds := duration if duration >= 0.0 else effect.duration
	var entry: ActiveEffect = _active.get(effect.id)
	if entry == null:
		entry = ActiveEffect.new()
		entry.time_left = seconds
		_active[effect.id] = entry
	else:
		entry.stacks = mini(entry.stacks + 1, effect.max_stacks)
		var stays_permanent := entry.time_left <= 0.0 or seconds <= 0.0
		entry.time_left = 0.0 if stays_permanent else maxf(entry.time_left, seconds)
	entry.effect = effect
	_update_invulnerability()
	effect_applied.emit(effect, entry.stacks)
	if is_player and effect.show_in_hud:
		SignalBus.status_applied.emit(effect.id, effect.display_name, effect.icon, entry.time_left,
				entry.stacks, effect.is_debuff)

## Ends an effect early, with all its stacks.
func remove(id: StringName) -> void:
	var entry: ActiveEffect = _active.get(id)
	if entry == null:
		return
	_active.erase(id)
	_update_invulnerability()
	effect_removed.emit(entry.effect)
	if is_player and entry.effect.show_in_hud:
		SignalBus.status_removed.emit(id)

## Ends every effect (also done when the actor dies).
func clear() -> void:
	for id: StringName in _active.keys():
		remove(id)

func has_effect(id: StringName) -> bool:
	return _active.has(id)

## Seconds left; 0 = permanent or not active.
func get_time_left(id: StringName) -> float:
	return _active[id].time_left if _active.has(id) else 0.0

## 0 = not active.
func get_stacks(id: StringName) -> int:
	return _active[id].stacks if _active.has(id) else 0

func is_invulnerable() -> bool:
	return _invulnerable

func save_state() -> Dictionary:
	var saved := []
	for id: StringName in _active:
		var entry: ActiveEffect = _active[id]
		saved.append({"id": str(id), "path": entry.effect.resource_path, "stacks": entry.stacks,
				"time_left": entry.time_left, "hits": entry.hits, "protection_left": entry.protection_left})
	return {"effects": saved}

func load_state(data: Dictionary) -> void:
	clear()
	_was_loaded = true
	for saved: Dictionary in data.get("effects", []):
		var effect := _find_effect(saved["id"], saved["path"])
		if effect == null:
			push_warning("StatusEffectsComponent: \"%s\" is not in starting_effects and has no .tres file, so it cannot be loaded." % saved["id"])
			continue
		var entry := ActiveEffect.new()
		entry.effect = effect
		entry.stacks = saved["stacks"]
		entry.time_left = saved["time_left"]
		entry.hits = saved["hits"]
		entry.protection_left = saved["protection_left"]
		_active[effect.id] = entry
		effect_applied.emit(effect, entry.stacks)
		if is_player and effect.show_in_hud:
			SignalBus.status_applied.emit(effect.id, effect.display_name, effect.icon, entry.time_left,
					entry.stacks, effect.is_debuff)
	_update_invulnerability()

func _find_effect(id: String, path: String) -> StatusEffect:
	for effect in starting_effects:
		if effect and effect.id == StringName(id):
			return effect
	# Only files of the game; "::" marks a resource inside a scene, which has no file.
	if path.begins_with("res://") and not path.contains("::") and ResourceLoader.exists(path):
		return load(path) as StatusEffect
	return null

func _apply_starting_effects() -> void:
	if _was_loaded:
		return
	for effect in starting_effects:
		apply(effect)

func _on_damaged(_amount: float, _source: Node) -> void:
	for entry: ActiveEffect in _active.values():
		if entry.effect.invulnerability != StatusEffect.Invulnerability.AFTER_HITS:
			continue
		entry.hits += 1
		if entry.hits >= entry.effect.hits_to_trigger:
			entry.hits = 0
			entry.protection_left = entry.effect.trigger_seconds
	_update_invulnerability()

func _update_invulnerability() -> void:
	var now := false
	for entry: ActiveEffect in _active.values():
		if entry.effect.invulnerability == StatusEffect.Invulnerability.WHILE_ACTIVE or entry.protection_left > 0.0:
			now = true
			break
	if now == _invulnerable:
		return
	_invulnerable = now
	if _health:
		_health.invulnerable = now
	invulnerability_changed.emit(now)
