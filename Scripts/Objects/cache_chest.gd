class_name CacheChest
extends StaticBody2D
## A one-time reward cache (Hunter's Cache, Watchtower Cache). It only reports `opened`; the
## level decides what the gold means ("signal up").

signal opened(gold: int, gems: int)

const CLOSED_REGION: Rect2 = Rect2(0.0, 0.0, 16.0, 16.0)
# chest_01.png holds four 16x16 frames; frame 2 is an open one. Swap here if you prefer another.
const OPEN_REGION: Rect2 = Rect2(32.0, 0.0, 16.0, 16.0)

@export var gold: int = 25
@export var gems: int = 0

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _interactable: LobbyInteractable = $Interactable

var is_open: bool = false


func _ready() -> void:
	add_to_group(&"reward_caches")
	_interactable.interacted.connect(_on_interacted)


func _on_interacted() -> void:
	if is_open:
		return
	is_open = true
	AudioManager.play_sfx(&"chest_open")
	AudioManager.play_sfx(&"coin")
	_sprite.region_rect = OPEN_REGION
	_interactable.set_deferred("monitoring", false)
	_interactable.hide()  # hides the [E] prompt too
	var reward_text: String = "+%d gold" % gold if gold > 0 else ""
	if gems > 0:
		reward_text += "%s+%d gems" % ["  " if not reward_text.is_empty() else "", gems]
	FloatingText.spawn(self, global_position + Vector2(0.0, -18.0), reward_text, Color(1.0, 0.9, 0.4))
	opened.emit(gold, gems)
