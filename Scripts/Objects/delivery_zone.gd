class_name DeliveryZone
extends Area2D
## Where a letter is handed over (GDD "DeliveryZone"). Reusable for the training gate and for
## Millbrook Gate. It never decides what delivery means: it only emits `letter_delivered`
## ("signal up"); the quest or level script reacts.
## Layer 8 (Trigger), mask 2 (Player) - set in the scene.

signal letter_delivered
signal delivery_refused  # E pressed without the letter

@export var prompt_text: String = "Deliver letter"
@export var refused_text: String = "Need the letter"
@export var ring_color: Color = Color(1.0, 0.9, 0.4)

@onready var _prompt: Label = $Prompt

# The level sets this when the letter is handed to the player.
var carrying_letter: bool = false:
	set(value):
		carrying_letter = value
		_refresh_prompt()
# Highlighted and ready to accept a delivery. A finished zone turns itself off.
var enabled: bool = true:
	set(value):
		enabled = value
		queue_redraw()
		_refresh_prompt()

var _player_in_range: bool = false
var _pulse: float = 0.0


func _ready() -> void:
	_prompt.add_theme_font_size_override("font_size", 8)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_prompt()


func _process(delta: float) -> void:
	if enabled and carrying_letter:
		_pulse += delta * 3.0
		queue_redraw()


# _unhandled_input so open UI (dialogue) can consume the key first.
func _unhandled_input(event: InputEvent) -> void:
	if not (enabled and _player_in_range and event.is_action_pressed("interact")):
		return
	get_viewport().set_input_as_handled()
	if carrying_letter:
		enabled = false
		AudioManager.play_sfx(&"gate_open")
		letter_delivered.emit()
	else:
		delivery_refused.emit()


func _draw() -> void:
	if not (enabled and carrying_letter):
		return
	var r: float = 18.0 + sin(_pulse) * 1.5
	draw_circle(Vector2.ZERO, r - 1.0, Color(ring_color, 0.18))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, ring_color, 1.5)


func _refresh_prompt() -> void:
	if _prompt == null:
		return
	# Touch devices have no E key, so show a generic verb there (same rule as lobby_interactable).
	var key_hint: String = "Tap" if DisplayServer.is_touchscreen_available() else "[E]"
	_prompt.text = "%s %s" % [key_hint, prompt_text if carrying_letter else refused_text]
	_prompt.visible = enabled and _player_in_range


func _on_body_entered(_body: Node2D) -> void:
	_player_in_range = true
	_refresh_prompt()


func _on_body_exited(_body: Node2D) -> void:
	_player_in_range = false
	_refresh_prompt()
