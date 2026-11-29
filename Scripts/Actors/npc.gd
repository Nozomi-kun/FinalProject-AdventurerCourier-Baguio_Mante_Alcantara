class_name Npc
extends StaticBody2D
## Stationary talkable character (GDD: non-combat NPCs). The child "Interactable" shows the
## [E] prompt; this script only turns its signal into `talked`, so the level decides what the
## NPC says ("signal up").

signal talked(npc: Npc)

@export var display_name: String = "NPC"

@onready var _interactable: Area2D = $Interactable


func _ready() -> void:
	_interactable.connect(&"interacted", _on_interacted)


func _on_interacted() -> void:
	talked.emit(self)
