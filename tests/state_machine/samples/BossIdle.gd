extends State
## Waits for `duration`, but roars once when the health drops below half.

@export var health: HealthComponent

var _has_roared: bool = false

func physics_update(machine: StateMachine, _delta: float) -> void:
	if not _has_roared and health.get_health_ratio() < 0.5:
		_has_roared = true
		machine.change_state(&"roar")
