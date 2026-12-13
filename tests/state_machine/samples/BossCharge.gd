extends State
## Runs straight at where the player was, until it hits a wall.

@export var speed: float = 620.0
@export var contact: Hitbox

func enter(machine: StateMachine) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	var direction := machine.body.global_position.direction_to(player.global_position)
	machine.body.velocity = direction * speed
	machine.facing_changed.emit(direction)
	contact.active = true

func physics_update(machine: StateMachine, _delta: float) -> void:
	if machine.body.is_on_wall() and machine.time_in_state > 0.1:
		machine.change_state(&"dizzy")

func exit(_machine: StateMachine) -> void:
	contact.active = false
