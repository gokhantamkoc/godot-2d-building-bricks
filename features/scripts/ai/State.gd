class_name State
extends Node
## One state as a child node of a `StateMachine`, for complex actors. Its id is the node name in
## snake_case: `ChargeAttack` -> &"charge_attack". Every actor has its own copy, so a script extending
## State may keep variables and export nodes of the scene.
## Without a script it just lasts: an animation, a stun, a pause between attacks.
## The light, shared version with the same members is `StateResource`.

## Seconds until `next_state`. 0 = until something calls change_state().
@export var duration: float = 0.0
## Id of the state that follows after `duration`. Empty = the machine's initial state.
@export var next_state: StringName = &""
## On = the movers on this body run and pick the animation. Off = they are paused, the state's id is the
## animation, and the body only moves by the velocity this state sets. No effect without a mover.
@export var movers_active: bool = false

var id: StringName:
	get:
		return name.to_snake_case()

## The body stands still here (side view: it keeps falling). Set `machine.body.velocity` to move it.
func enter(_machine: StateMachine) -> void:
	pass

## Every physics frame. Set `machine.body.velocity`; the machine moves the body.
func physics_update(_machine: StateMachine, _delta: float) -> void:
	pass

## Undo here what enter() switched on; also called when the actor dies.
func exit(_machine: StateMachine) -> void:
	pass
