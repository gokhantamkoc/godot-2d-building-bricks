class_name StateMachine
extends Node
## Runs one state at a time for any CharacterBody2D (player, enemy, boss, NPC).
## Lives under `<Body>/Components` (or directly under the body). States come from two places and behave
## the same: `StateResource` files in `states` (light, shared by many actors) and `State` child nodes
## (complex actors). See gd-ai-state-machine for which one to use.
##
## Movers on the same body keep running while the state has `movers_active`, and then pick the animation.
## In every other state they are paused, the state's id is the animation, and this node moves the body:
## states only set `body.velocity`, they never call move_and_slide().

## The state's id, or the mover's own state (&"idle", &"walk") when the movers take over again.
signal state_changed(new_state: StringName)
## Never emitted by the machine itself: states emit it through `machine` (the sprite and shooter listen).
signal facing_changed(dir: Vector2)
## Like `facing_changed`, for the states' own actions (&"slam", &"swing").
signal action_triggered(action: StringName)
signal state_entered(id: StringName)
signal state_exited(id: StringName)

## Id of the first state. Empty = the first entry of `states`, else the first `State` child.
@export var initial_state: StringName = &""
## Light states. Give each one a unique `id`. The files are shared between actors.
@export var states: Array[StateResource] = []
## action_triggered of the sibling components -> state to switch to, from any state: {&"hurt": &"stunned"}.
@export var on_action: Dictionary[StringName, StringName] = {}
## Side view: the body falls with this gravity (px/s²) while its movers are paused or it has none.
## 0 = no gravity (top-down, flying).
@export var gravity: float = 0.0

var body: CharacterBody2D
## Id of the running state. Empty before the start and after death.
var current_state: StringName = &""
## Seconds since the running state was entered.
var time_in_state: float = 0.0
## This actor's own memory for `StateResource` scripts, which are shared and must not keep variables.
var data: Dictionary = {}

var _states: Dictionary = {}  # id -> State or StateResource
var _current: Object          # State or StateResource: same members, no common class
var _movers: Array[Node] = []
var _movers_running: bool = false
var _loaded_state: StringName = &""  # from a save: entered instead of the initial state
var _mover_state: StringName = &""  # what the movers last asked for, shown again when they resume

# Before any _ready, so the first state_changed of a mover is not missed.
func _enter_tree() -> void:
	if not _movers.is_empty():
		return
	for sibling in get_parent().get_children():
		if sibling != self and sibling.has_signal(&"state_changed") and not sibling is HealthComponent:
			_movers.append(sibling)
			sibling.connect(&"state_changed", func(state: StringName) -> void: _mover_state = state)
	_movers_running = not _movers.is_empty()

func _ready() -> void:
	body = get_parent() as CharacterBody2D
	if not body and get_parent():
		body = get_parent().get_parent() as CharacterBody2D
	assert(body != null, "StateMachine must be a child of a CharacterBody2D or its Components node")
	for state in states:
		if state != null:
			_add_state(state.id, state)
	for child in get_children():
		if child is State:
			_add_state((child as State).id, child)
	for sibling in get_parent().get_children():
		if sibling != self and sibling.has_signal(&"action_triggered"):
			sibling.connect(&"action_triggered", _on_action_triggered)
		if sibling is HealthComponent:
			(sibling as HealthComponent).died.connect(_on_died)
	_start.call_deferred()  # after the _ready of the body, which connects the signals

func _physics_process(delta: float) -> void:
	if _current == null:
		return
	time_in_state += delta
	if _current.duration > 0.0 and time_in_state >= _current.duration:
		change_state(_current.next_state if _current.next_state != &"" else initial_state)
	if _current != null:
		_current.physics_update(self, delta)
	if not _movers_running:
		body.velocity.y += gravity * delta
		if body.velocity != Vector2.ZERO:
			body.move_and_slide()

## Leaves the running state and enters `id`. The running state can be entered again: it starts over.
## Returns false for an unknown id and on a dead actor. Do not call it from a state's exit().
func change_state(id: StringName) -> bool:
	if process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	if not _states.has(id):
		push_error("StateMachine on %s: no state \"%s\". States: %s" % [body.name, id, _states.keys()])
		return false
	# At the start nobody has heard the mover's first state yet: movers report it in their _ready.
	var show_mover_state := _current == null or not _movers_running
	_exit_current()
	var next: Object = _states[id]
	_current = next
	current_state = id
	time_in_state = 0.0
	_run_movers(next.movers_active)
	if not _movers_running:
		body.velocity = Vector2(0.0, body.velocity.y) if gravity > 0.0 else Vector2.ZERO
		state_changed.emit(id)
	elif show_mover_state and _mover_state != &"":
		state_changed.emit(_mover_state)
	# Listeners may already have changed the state again.
	if _current == next:
		state_entered.emit(id)
	if _current == next:
		next.enter(self)
	return true

func _start() -> void:
	if _states.is_empty():
		push_warning("StateMachine on %s has no states." % body.name)
		return
	if initial_state == &"":
		initial_state = _states.keys()[0]
	if current_state == &"":
		change_state(_loaded_state if _states.has(_loaded_state) else initial_state)

## The running state starts over after loading. `data` and the variables of State nodes are not included.
func save_state() -> Dictionary:
	return {"state": str(current_state)}

func load_state(saved: Dictionary) -> void:
	_loaded_state = StringName(saved.get("state", ""))
	if _current != null and _states.has(_loaded_state):
		change_state(_loaded_state)

func _add_state(id: StringName, state: Object) -> void:
	if id == &"" or _states.has(id):
		push_error("StateMachine on %s: state id \"%s\" is empty or used twice." % [body.name, id])
		return
	_states[id] = state

func _exit_current() -> void:
	if _current == null:
		return
	var last := _current
	var last_id := current_state
	_current = null
	current_state = &""
	last.exit(self)
	state_exited.emit(last_id)

func _run_movers(active: bool) -> void:
	active = active and not _movers.is_empty()
	if active == _movers_running:
		return
	_movers_running = active
	for mover in _movers:
		mover.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED

func _on_action_triggered(action: StringName) -> void:
	if on_action.has(action):
		change_state(on_action[action])

# HealthComponent has already switched this node off, unless stop_state_drivers_on_death is off.
func _on_died() -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED:
		_exit_current()
