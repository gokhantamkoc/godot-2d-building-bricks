class_name StateResource
extends Resource
## One state as a .tres file in `StateMachine.states`, for simple actors and large numbers of them.
## The file is shared by every actor that uses it, so a script extending StateResource must not keep
## variables: use `machine.time_in_state` and `machine.data` instead.
## The version for complex actors, with the same members, is the `State` node.

## Unique name within the machine, also the animation name.
@export var id: StringName = &""
## Seconds until `next_state`. 0 = until something calls change_state().
@export var duration: float = 0.0
## Id of the state that follows after `duration`. Empty = the machine's initial state.
@export var next_state: StringName = &""
## On = the movers on this body run and pick the animation. Off = they are paused, the state's id is the
## animation, and the body only moves by the velocity this state sets. No effect without a mover.
@export var movers_active: bool = false

## The body stands still here (side view: it keeps falling). Set `machine.body.velocity` to move it.
func enter(_machine: StateMachine) -> void:
	pass

## Every physics frame. Set `machine.body.velocity`; the machine moves the body.
func physics_update(_machine: StateMachine, _delta: float) -> void:
	pass

## Undo here what enter() switched on; also called when the actor dies.
func exit(_machine: StateMachine) -> void:
	pass
