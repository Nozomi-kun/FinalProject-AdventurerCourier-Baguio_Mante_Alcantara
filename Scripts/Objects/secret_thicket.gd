class_name SecretThicket
extends StaticBody2D
## Overgrown thicket that hides a secret trail (Level 1: the Hunter's Cache route). It looks
## like ordinary forest until the player searches it with the Interact key; then the foliage
## fades, the collision opens and `revealed` is emitted for the level to react ("signal up").
## Children expected: CollisionShape2D, Interactable (LobbyInteractable), Visuals (Node2D).

signal revealed

@export var fade_time: float = 0.8
## False = no [E] prompt here; something else must call reveal() (Level 1: the standing stone).
@export var search_to_reveal: bool = true

@onready var _shape: CollisionShape2D = $CollisionShape2D
@onready var _interactable: LobbyInteractable = $Interactable
@onready var _visuals: Node2D = $Visuals

var is_revealed: bool = false


func _ready() -> void:
	if search_to_reveal:
		_interactable.interacted.connect(reveal)
	else:
		_interactable.set_deferred("monitoring", false)  # no prompt, so the mouth looks like plain forest
		_interactable.hide()


func reveal() -> void:
	if is_revealed:
		return
	is_revealed = true
	AudioManager.play_sfx(&"secret_reveal")
	_shape.set_deferred("disabled", true)  # the path opens at once, the fade is cosmetic
	_interactable.set_deferred("monitoring", false)
	_interactable.hide()  # hides the [E] prompt too
	var tween: Tween = create_tween()
	tween.tween_property(_visuals, "modulate:a", 0.0, fade_time)
	tween.tween_callback(_visuals.hide)
	revealed.emit()
