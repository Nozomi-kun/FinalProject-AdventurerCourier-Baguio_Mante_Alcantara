class_name Hurtbox
extends Area2D
## The part of a character that can be hit. It does not decide damage itself: it announces
## the hit and the owner reacts, so players and enemies can handle hits differently.
## Layers: player hurtbox = 2, enemy hurtbox = 3. It only needs to be detectable.

signal hit_received(damage: float, source_position: Vector2, knockback: float, stun_time: float)

var enabled: bool = true:
	set(value):
		enabled = value
		# Deferred: this is often switched from inside a physics callback.
		set_deferred("monitorable", value)


func _ready() -> void:
	monitoring = false  # hurtboxes are only ever detected, never detect


func receive_hit(damage: float, source_position: Vector2, knockback: float, stun_time: float) -> void:
	if enabled:
		hit_received.emit(damage, source_position, knockback, stun_time)
