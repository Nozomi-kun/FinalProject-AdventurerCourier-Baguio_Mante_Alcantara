extends Area2D
## Doorway trigger. Layer 8 (Trigger), mask 2 (Player) - set in the scene.

# Chosen in the Inspector so doors never hardcode paths in script.
@export_file("*.tscn") var target_scene: String = ""


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(_body: Node2D) -> void:
	# An empty target is normal (the front door before a quest is accepted); the level script
	# reacts to the same body_entered signal with a hint instead.
	if target_scene.is_empty():
		return
	if not ResourceLoader.exists(target_scene):
		push_warning("Exit '%s' points at a missing scene: %s" % [name, target_scene])
		return
	AudioManager.play_sfx(&"door_open")  # the player outlives the scene change, so it finishes playing
	# Deferred: changing scenes inside a physics callback can error.
	get_tree().change_scene_to_file.call_deferred(target_scene)
