class_name PotionPickup
extends Area2D
## A Healing Potion lying on the road. Walking over it reports `collected`; the level checks
## the carry limit and calls queue_free() only if the potion was really taken, so a full
## satchel leaves it on the ground (GDD).
## Layer 7 (Pickup), mask 2 (Player) - set in the scene.

signal collected(pickup: PotionPickup)

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group(&"potion_pickups")
	body_entered.connect(_on_body_entered)
	# A slow bob so the pickup reads as something you can take.
	var tween: Tween = create_tween().set_loops()
	tween.tween_property(_sprite, "position:y", -2.0, 0.6).as_relative()
	tween.tween_property(_sprite, "position:y", 2.0, 0.6).as_relative()


func _on_body_entered(_body: Node2D) -> void:
	collected.emit(self)
