class_name Saveable
extends Node
## Makes one object part of the save: player, enemy, pickup, chest, door, moving platform...
## Add it under the object's `Components` node, or directly under the object. SaveManager then keeps the
## object's position, the state of its bricks, whether it is gone (killed, collected), and `properties`.
##
## A brick or script takes part by having both `save_state() -> Dictionary` and
## `load_state(data: Dictionary)`. A brick with `is_gone() -> bool` can say that the object does not
## exist any more although its node still does (a corpse, a pickup playing its collect animation).
##
## The player (body in `player_group`) takes its state along from level to level. Its position only comes
## back when a save is loaded; after walking through a door the level decides where it stands.

const GROUP := &"saveable"

## Position and rotation. Off for things that an animation or the level moves.
@export var save_position: bool = true
## Health, stats, buffs, ammo... of every brick and script on the object that has save_state().
@export var save_components: bool = true
## Stays away once it was collected or killed. Off = it is back after a load or a new visit.
@export var remember_gone: bool = true
## More variables to keep, without code: "is_open", or "Lid:rotation" for one of a child node.
## Plain data only (numbers, text, vectors, colours, arrays, dictionaries), no nodes or resources.
@export var properties: PackedStringArray = PackedStringArray()
@export var player_group: StringName = &"player"

## The object this node saves.
var target: Node
## Set by SaveManager: the path in the level, or the node name of an object that was spawned.
var id: String = ""
## Set by SaveManager: added while the game runs, so it has to be created again on load.
var is_spawned: bool = false

func _enter_tree() -> void:
	target = get_parent()
	if target.name == &"Components" and target.get_parent():
		target = target.get_parent()
	add_to_group(GROUP)

func _ready() -> void:
	SaveManager.register(self)

## The player's state belongs to the run, not to one level.
func is_carried() -> bool:
	return target.is_in_group(player_group)

func is_gone() -> bool:
	if target.is_queued_for_deletion():
		return true
	for node in _get_parts(&"is_gone"):
		if node.call(&"is_gone"):
			return true
	return false

## Everything except the position.
func save_state() -> Dictionary:
	var parts := {}
	if save_components:
		for node in _get_parts(&"save_state"):
			parts[str(target.get_path_to(node))] = node.call(&"save_state")
	var values := {}
	for property in properties:
		var node := _get_property_node(property)
		if node == null:
			continue
		var value: Variant = node.get_indexed(_get_property_path(property))
		if typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]:
			push_warning("Saveable on %s: \"%s\" holds a node or resource, which cannot be saved." % [target.name, property])
			continue
		values[property] = value
	return {"parts": parts, "properties": values}

func load_state(data: Dictionary) -> void:
	if save_components:
		var parts: Dictionary = data.get("parts", {})
		for path: String in parts:
			var node := target.get_node_or_null(path)
			if node and node.has_method(&"load_state"):
				node.call(&"load_state", parts[path])
	var values: Dictionary = data.get("properties", {})
	for property in properties:
		var node := _get_property_node(property)
		if node and values.has(property):
			node.set_indexed(_get_property_path(property), values[property])

## Empty when there is no position to keep.
func save_transform() -> Dictionary:
	var node := target as Node2D
	if node == null or not save_position:
		return {}
	var position := node.global_position
	for part in _get_parts(&"get_save_position"):
		position = part.call(&"get_save_position")  # halfway between two grid cells or lanes
	return {"position": position, "rotation": node.rotation}

func load_transform(data: Dictionary) -> void:
	var node := target as Node2D
	if node == null or not save_position or not data.has("position"):
		return
	node.global_position = data["position"]
	node.rotation = data.get("rotation", node.rotation)
	node.reset_physics_interpolation()

## The target and everything below it that has `method`, without objects that have their own Saveable.
func _get_parts(method: StringName) -> Array[Node]:
	var found: Array[Node] = []
	var open: Array[Node] = [target]
	while not open.is_empty():
		var node: Node = open.pop_back()
		if node != self and node.has_method(method):
			found.append(node)
		for child in node.get_children():
			if not _has_own_saveable(child):
				open.append(child)
	return found

func _has_own_saveable(node: Node) -> bool:
	if node == get_parent():
		return false
	for parent: Node in [node, node.get_node_or_null(^"Components")]:
		if parent:
			for child in parent.get_children():
				if child != self and child.is_in_group(GROUP):
					return true
	return false

func _get_property_node(property: String) -> Node:
	var node := target.get_node_or_null(property.get_slice(":", 0)) if property.contains(":") else target
	if node == null or not _get_property_path(property).get_subname(0) in node:
		push_warning("Saveable on %s: there is no \"%s\"." % [target.name, property])
		return null
	return node

func _get_property_path(property: String) -> NodePath:
	return NodePath(":" + property.substr(property.find(":") + 1))
