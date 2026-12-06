extends Node2D
## PICKUP EYE TEST + BLUEPRINT for Pickup + PickupMagnet (gd-world-pickup).
##
## Run this scene (F6), walk over things and press the keys. Circles are drawn by this script (test art).
## How it is wired (open the scene tree to see it):
##   samples/Coin.tscn          score 10 + inventory tally, own magnet radius 56, pop
##   samples/Key.tscn           inventory tally, ignores the player magnet, fly-up
##   samples/HealthPotion.tscn  heals 25, respawns after 5 s
##   samples/ManaOrb.tscn       restores 30 "mana" (StatPoolComponent), magnet 80, spins
##   samples/Gem.tscn           score 50, dropped with Pickup.spawn_drop(), despawns after 6 s (blinks)
##   Each sample: Area2D + Pickup.gd, Sprite2D (test art), CollisionShape2D, SoundComponent (sounds[&"collect"])
##   Player/Components/PickupMagnet  collector-side magnet (key 4 toggles 0 <-> 160 px)
##   Coin.collected -> _on_coin_collected: a listener connected in the INSPECTOR (Node > Signals)
## AdvancedHud shows health / mana / score; the inventory line listens to SignalBus.inventory_changed.

const HELP := """PICKUP TEST   WASD/arrows move · 1 drop 5 gems from the chest · 2 hurt player · 3 spend 30 mana
4 toggle player magnet (0 / 160 px) · 5 use a key (GameState.spend_item) · R reset"""

const GEM := preload("res://tests/pickup/samples/Gem.tscn")
const MAGNET_ON := 160.0

@onready var _player: Node2D = $Player
@onready var _health: HealthComponent = $Player/Components/HealthComponent
@onready var _mana: StatPoolComponent = $Player/Components/Mana
@onready var _magnet: PickupMagnet = $Player/Components/PickupMagnet
@onready var _chest: Marker2D = $Chest
@onready var _inventory: Label = %Inventory
@onready var _status: Label = %Status

func _ready() -> void:
	%Help.text = HELP
	GameState.is_game_active = true
	SignalBus.inventory_changed.connect(func(_id: StringName, _count: int) -> void: _show_inventory())
	SignalBus.item_collected.connect(func(id: StringName, amount: int) -> void:
		_status.text = "SignalBus.item_collected(%s, %d)" % [id, amount])
	_show_inventory()

func _process(_delta: float) -> void:
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			Pickup.spawn_drop(GEM, _chest.global_position, self, 5)  # THE CORE CALL for loot drops
		KEY_2:
			_health.take_damage(30.0)
		KEY_3:
			_mana.spend(30.0)
		KEY_4:
			_magnet.radius = 0.0 if _magnet.radius > 0.0 else MAGNET_ON
			_status.text = "Player magnet radius %d" % _magnet.radius
		KEY_5:
			_status.text = "Door opened with a key" if GameState.spend_item(&"key") else "No key"
		KEY_R:
			SignalBus.restart_requested.emit()  # resets score and the item tally, reloads

## Connected in the inspector on Coin1 (Node > Signals > collected): any pickup action can live here.
func _on_coin_collected(_collector: Node2D, _item_id: StringName, _amount: int) -> void:
	_status.text = "Coin1.collected -> inspector-connected listener"

func _show_inventory() -> void:
	_inventory.text = "Tally   coins %d   keys %d" % [GameState.get_item_count(&"coin"), GameState.get_item_count(&"key")]

# --- Test art only ---
func _draw() -> void:
	draw_circle(_player.position, 16.0, Color(0.3, 0.6, 1.0))
	if _magnet.radius > 0.0:
		draw_arc(_player.position, _magnet.radius, 0.0, TAU, 64, Color(0.5, 0.8, 1.0, 0.35), 2.0)
	draw_rect(Rect2(_chest.position - Vector2(22, 16), Vector2(44, 32)), Color(0.55, 0.35, 0.15))
