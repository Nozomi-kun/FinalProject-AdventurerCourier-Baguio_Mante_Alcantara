class_name LobbyInteractable
extends Area2D
## Proximity interactable (desk, board, counter...). Emits `interacted` and nothing else,
## so the hub scene decides what happens ("signal up").
## Layer 6 (Interactable), mask 2 (Player) - set in the scene.

signal interacted

@export var prompt_text: String = "Talk"

@onready var _prompt: Label = $Prompt

var _player_in_range: bool = false


func _ready() -> void:
	_ensure_interact_action()
	# Touch devices have no E key, so show a generic verb there.
	var key_hint: String = "Tap" if DisplayServer.is_touchscreen_available() else "[E]"
	_prompt.text = "%s %s" % [key_hint, prompt_text]
	_prompt.add_theme_font_size_override("font_size", 8)
	_prompt.hide()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


# _unhandled_input so open UI (dialogue, shops) can consume the key first.
func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		interacted.emit()


func _on_body_entered(_body: Node2D) -> void:
	_player_in_range = true
	_prompt.show()


func _on_body_exited(_body: Node2D) -> void:
	_player_in_range = false
	_prompt.hide()


# Registers "interact" (E) at runtime if the Input Map doesn't have it yet.
func _ensure_interact_action() -> void:
	if InputMap.has_action("interact"):
		return
	InputMap.add_action("interact")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	InputMap.action_add_event("interact", key)
