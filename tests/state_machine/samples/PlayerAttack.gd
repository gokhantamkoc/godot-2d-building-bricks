extends State
## Opens the sword while the state lasts. Points at a node of the scene, so it is a State, not a .tres.

@export var sword: Hitbox

func enter(machine: StateMachine) -> void:
	sword.active = true
	machine.action_triggered.emit(&"swing")

func exit(_machine: StateMachine) -> void:
	sword.active = false
