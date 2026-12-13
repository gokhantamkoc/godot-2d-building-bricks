extends State
## Player walks with its mover (movers_active is on) and may start an attack.

@export var attack_action: StringName = &"action_secondary"

func physics_update(machine: StateMachine, _delta: float) -> void:
	if Input.is_action_just_pressed(attack_action):
		machine.change_state(&"attack")
