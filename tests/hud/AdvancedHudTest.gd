extends Node2D
## ADVANCED HUD EYE TEST + BLUEPRINT for AdvancedHud, HudStatBar, HudStatusRow (gd-ui-advanced-hud)
## and StatPoolComponent (gd-rpg-stat-pool).
##
## Run this scene (F6) and press the keys. Circles are drawn by this script only (test art).
## How it is wired (open the scene tree to see it):
##   Player (group "player")/Components: HealthComponent, StatPoolComponent "mana", StatPoolComponent "energy"
##     -> SignalBus.player_health_changed / player_stat_changed -> AdvancedHud -> the HudStatBars with that stat
##   UILayer/AdvancedHud (editable children): HealthBar (scene default) + ManaBar, EnergyBar added here;
##     StatusRow (ICON_AND_LABEL, scene default) + LabelRow (LABEL) + IconRow (ICON) added here
##   Enemy/HealthBar: a HudStatBar with `source` = the enemy's HealthComponent (world bar, hidden until hit)
## Game code only emits SignalBus events for statuses, e.g.:
##   SignalBus.status_applied.emit(&"poison", "Poison", icon, 6.0, stacks, true)
##   SignalBus.status_removed.emit(&"poison")

const HELP := """ADVANCED HUD TEST   1 hurt · 2 heal · 3 cast (mana 25) · 4 sprint (energy 20) · 5 Haste 8s · 6 Poison 6s (stacks)
7 Blessing on/off (no timer) · 8 Well Fed 75s · 9 Focus 10s (no icon) · 0 clear statuses · E hit enemy · R reset"""

const ICON_BUFF := preload("res://tests/hud/samples/icon_buff.tres")
const ICON_DEBUFF := preload("res://tests/hud/samples/icon_debuff.tres")
const ICON_BLESSING := preload("res://tests/hud/samples/icon_blessing.tres")

@onready var _player: Node2D = $Player
@onready var _health: HealthComponent = $Player/Components/HealthComponent
@onready var _mana: StatPoolComponent = $Player/Components/Mana
@onready var _energy: StatPoolComponent = $Player/Components/Energy
@onready var _enemy: Node2D = $Enemy
@onready var _enemy_health: HealthComponent = $Enemy/Components/HealthComponent
@onready var _status: Label = %Status

var _poison_stacks := 0
var _blessed := false
var _active_ids: Array[StringName] = []

func _ready() -> void:
	%Help.text = HELP
	_mana.depleted.connect(func(_stat: StringName) -> void: _status.text = "Mana depleted")

func _process(_delta: float) -> void:
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_health.take_damage(15.0)
		KEY_2:
			_health.heal(20.0)
		KEY_3:
			_status.text = "Cast!" if _mana.spend(25.0) else "Not enough mana"  # THE CORE CALL for pools
		KEY_4:
			_status.text = "Sprint!" if _energy.spend(20.0) else "Too tired"
		KEY_5:
			_apply(&"haste", "Haste", ICON_BUFF, 8.0, 1, false)
		KEY_6:
			_poison_stacks = mini(_poison_stacks + 1, 5)
			_apply(&"poison", "Poison", ICON_DEBUFF, 6.0, _poison_stacks, true)
		KEY_7:
			_blessed = not _blessed
			if _blessed:
				_apply(&"blessing", "Blessing", ICON_BLESSING, 0.0, 1, false)
			else:
				SignalBus.status_removed.emit(&"blessing")
		KEY_8:
			_apply(&"well_fed", "Well Fed", ICON_BLESSING, 75.0, 1, false)
		KEY_9:
			_apply(&"focus", "Focus", null, 10.0, 1, false)
		KEY_0:
			for id in _active_ids:
				SignalBus.status_removed.emit(id)
			_active_ids.clear()
			_poison_stacks = 0
			_blessed = false
		KEY_E:
			if is_instance_valid(_enemy_health):
				_enemy_health.take_damage(20.0)
		KEY_R:
			get_tree().reload_current_scene()

func _apply(id: StringName, display_name: String, icon: Texture2D, duration: float, stacks: int, debuff: bool) -> void:
	SignalBus.status_applied.emit(id, display_name, icon, duration, stacks, debuff)  # THE CORE CALL
	if not id in _active_ids:
		_active_ids.append(id)

# --- Test art only ---
func _draw() -> void:
	draw_circle(_player.position, 24.0, Color(0.3, 0.6, 1.0))
	if is_instance_valid(_enemy):
		var dead := _enemy_health.is_dead
		draw_circle(_enemy.position, 24.0, Color(0.3, 0.3, 0.3) if dead else Color(0.9, 0.3, 0.3))
