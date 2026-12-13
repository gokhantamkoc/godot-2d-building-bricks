---
name: gd-ai-state-machine
description: Finite state machine (StateMachine) for players, enemies, bosses and NPCs, with states as light shared .tres files (StateResource) or as child nodes (State). Timed and signal-driven transitions, and per-state pausing of the movers. Invoke when an actor needs attack, stunned, telegraph, charge, or boss-pattern states.
---

# State Machine Brick

Runs one state at a time. The state's id is also the animation name, so sprites and sounds follow. It does not see, hear, or find paths; that is the planned `gd-ai-enemy`.

## Which kind of state
Both kinds run on the same `StateMachine` and have the same members. Decide per actor:

**Use `State` nodes if any of these is true, otherwise `StateResource` files:**
1. The actor has **5 or more states**.
2. A state needs **its own variables** beyond a value or two in `machine.data`.
3. A state needs **a node of the scene** in the Inspector (a Hitbox, a Marker2D, a ProjectileShooter).

| Typical actor | Kind |
|---|---|
| Slime, bat, turret, falling trap, critter: rest, act, stunned | `StateResource` |
| Player with attack and stunned, boss, mini-boss, NPC with a routine | `State` nodes |

Why the line is there (measured in Godot 4.6, 1000 actors):
- **Per frame there is no real difference** (0.8 to 1.1 µs per actor), so never choose files to make a boss faster.
- **Every node state costs about 5 µs when the actor spawns and 1.5 KB while it lives**; a file state costs almost nothing, as all actors share it. With up to 4 states this only matters for actors that spawn in large numbers, and those are the simple ones.
- From 5 states on, the transitions are easier to follow as named nodes in the scene tree than as a list of files.

When a simple actor grows past the line, convert it: change `extends StateResource` to `extends State`, add one child node per state, and copy the settings. The functions stay the same. Do not mix both kinds on one actor.

## Setup Instructions
1. Add a `Node` with `StateMachine` (`res://features/scripts/ai/StateMachine.gd`) under the actor's `Components`.
2. Add the states:
   - **Nodes:** one child `Node` per state with `State` (`res://features/scripts/ai/State.gd`) or a script extending it. The id is the node name in snake_case: `ChargeAttack` is `&"charge_attack"`.
   - **Files:** New Resource > `StateResource` (or a script extending it), set a unique `id`, and add the file to `states`.
3. Set `duration` and `next_state` for states that end by themselves, and `on_action` for reactions such as `{&"hurt": &"stunned"}`.
4. On a body with a mover, turn `movers_active` on for the states in which it may walk.
5. Side view: set `gravity`, or the body hangs in the air while its mover is paused.
6. Add an animation (and a `SoundComponent` sound, if any) named after each state without `movers_active`.

A state that only lasts for a while (stunned, telegraph, recover) needs no script.

## Writing a state
Put game-specific states next to the game's scenes, not in `features/`.
```gdscript
extends State  # or StateResource

@export var speed := 600.0

func enter(machine: StateMachine) -> void:
	machine.body.velocity = Vector2.LEFT * speed
	machine.facing_changed.emit(Vector2.LEFT)

func physics_update(machine: StateMachine, _delta: float) -> void:
	if machine.body.is_on_wall():
		machine.change_state(&"dizzy")

func exit(_machine: StateMachine) -> void:
	pass  # undo what enter() switched on
```
- **Only set `machine.body.velocity`; never call `move_and_slide()`.** The machine moves the body when no mover does.
- A `StateResource` script is shared by all its actors: keep no variables in it, use `machine.time_in_state` and `machine.data`.
- Do not call `change_state()` from `exit()`.
- Only movers are paused. To stop a player shooting while stunned, set the `ProjectileShooter`'s `enabled` in `enter()` and `exit()`.

## StateMachine exports
| Variable | Default | Purpose |
|---|---|---|
| `initial_state` | empty | Id of the first state. Empty = the first file, else the first child. |
| `states` | empty | `StateResource` files. |
| `on_action` | empty | Action of a sibling component -> state. Works from every state, so a `hurt` entry also interrupts attacks. For a boss that must not flinch, leave it out. |
| `gravity` | `0` px/s² | Side view: gravity while movers are paused or there is none. 0 = top-down or flying. |

## State and StateResource exports
| Variable | Default | Purpose |
|---|---|---|
| `id` | empty | `StateResource` only. |
| `duration` | `0` s | Seconds until `next_state`. 0 = until `change_state()`. |
| `next_state` | empty | Empty = back to `initial_state`. |
| `movers_active` | `false` | On = the mover runs and picks the animation. Off = the mover is paused and the state's id is the animation. No effect without a mover. |

## Behaviour
- Entering a state without movers stops the body; on a machine with `gravity` it keeps its vertical speed.
- When the movers resume, their last animation is sent again. A dash that was interrupted is over, it does not continue.
- A state can be entered again while it runs: it starts over (a second hit restarts the stun). Add a hit protection buff (`gd-rpg-status-effects`) so the player cannot be stunned without end.
- Death (`HealthComponent`) leaves the running state through `exit()`, so nothing it switched on stays on. A dead actor accepts no new state.
- Movers are the sibling components with a `state_changed` signal, except `HealthComponent`.
- Pause and hitstop stop the timers.

## Code API
- `change_state(id) -> bool`: false for an unknown id (with an error listing the valid ones) or a dead actor. From a spell or a trap: `body.get_node("Components/StateMachine").change_state(&"stunned")`.
- `body`, `current_state`, `time_in_state`, `data`.
- `save_state()` / `load_state(data)`: called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `state_changed(StringName)`: the animation to play. The state's id, or the mover's own state while movers run.
- `state_entered(id)`, `state_exited(id)`: always the state's id. Use these for game logic.
- `facing_changed(Vector2)`, `action_triggered(StringName)`: emitted by your states through `machine`, for the sprite, `SoundComponent`, particles and `ProjectileShooter`.

## Blueprint
`tests/state_machine/StateMachineTest.tscn` (template only), states in `samples/`: a player that walks, attacks and gets stunned, a boss with five node states that charges into walls, and three grunts sharing the same three files.
