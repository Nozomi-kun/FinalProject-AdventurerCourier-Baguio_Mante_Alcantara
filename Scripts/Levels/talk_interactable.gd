class_name TalkInteractable
extends LobbyInteractable
## A character you can chat with. The lobby script reads `dialogue` + `dialogue_key` when
## `interacted` fires, so adding a talker is: place the node, assign a DialogueSet.

@export var dialogue: DialogueSet
@export var dialogue_key: StringName = &"default"
