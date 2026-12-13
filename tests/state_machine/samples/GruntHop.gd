extends StateResource
## Hops in a random direction, slowing down. Shared by all grunts, so the direction is kept in machine.data.

@export var speed: float = 260.0

func enter(machine: StateMachine) -> void:
	machine.data[&"hop"] = Vector2.from_angle(randf() * TAU)

func physics_update(machine: StateMachine, _delta: float) -> void:
	var direction: Vector2 = machine.data[&"hop"]
	machine.body.velocity = direction * speed * (1.0 - machine.time_in_state / duration)
