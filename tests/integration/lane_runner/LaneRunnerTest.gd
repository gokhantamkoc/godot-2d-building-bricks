extends Node2D
## LANE RUNNER INTEGRATION TEST + BLUEPRINT: LaneMover + Spawner + CountdownOverlay + HudIconBar
## (+ Hitbox/Hurtbox/HealthComponent, Pickup).
##
## Run this scene (F6). Press Enter / Space / gamepad A, wait for the countdown, then dodge.
## How it is wired (open the scene tree to see it):
##   Player/Components/LaneMover   3 lanes 120 px apart, Hurtbox listed in airborne_disabled_areas
##   Player/Components/HealthComponent  3 hp (one heart per hit)
##   Player/Components/StatusEffectsComponent  1 s protection after each hit
##   RockSpawner / CoinSpawner     one Marker2D per lane above the screen; spawned scenes scroll
##                                 down by themselves (samples/Scroll.gd = the world scroll)
##   UILayer/CountdownOverlay      wait_for_start, then 3-2-1-GO (the tree is paused until GO)
##   UILayer/AdvancedHud/Hearts    HudIconBar for "health" (text until icon_full is set)
## Circles are test art (samples/TestArt.gd).

const HELP := """LANE RUNNER TEST   Left/Right (A/D, D-pad, stick) change lane · Up/W/Space/A jump
Rocks hurt (1 heart), jumping clears them · coins score · R reset"""

@onready var _lanes: LaneMover = $Player/Components/LaneMover

func _ready() -> void:
	%Help.text = HELP
	$RockSpawner.spawned.connect(func(_node: Node, point: Node2D) -> void:
		%Status.text = "RockSpawner.spawned at %s" % point.name)
	SignalBus.countdown_finished.connect(func() -> void: %Status.text = "SignalBus.countdown_finished")
	_lanes.action_triggered.connect(func(action: StringName) -> void:
		%Status.text = "LaneMover.action_triggered(%s)" % action)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		SignalBus.restart_requested.emit()

func _draw() -> void:
	for i in 4:
		var x := 400.0 + (i - 1.5) * 120.0
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(1, 1, 1, 0.25), 2.0)
