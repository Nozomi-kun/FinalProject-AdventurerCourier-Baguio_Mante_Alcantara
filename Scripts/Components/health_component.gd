class_name HealthComponent
extends Node
## Hit points for anything that can be hurt. It only keeps the numbers and announces changes
## ("signal up"); the owner decides how to react (knockback, animation, death).

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, source_position: Vector2)
signal healed(amount: float)
signal died

@export var max_health: float = 100.0

var current_health: float = 0.0
var is_dead: bool = false


func _ready() -> void:
	if current_health <= 0.0 and not is_dead:
		current_health = max_health
	health_changed.emit(current_health, max_health)


# Returns the damage actually dealt (0 if already dead).
func take_damage(amount: float, source_position: Vector2 = Vector2.ZERO) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var dealt: float = minf(amount, current_health)
	current_health -= dealt
	damaged.emit(dealt, source_position)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		is_dead = true
		died.emit()
	return dealt


# Returns the amount actually healed (never above max).
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var gained: float = minf(amount, max_health - current_health)
	if gained <= 0.0:
		return 0.0
	current_health += gained
	healed.emit(gained)
	health_changed.emit(current_health, max_health)
	return gained


# Full heal and back to life; used for respawns and mission retries.
func reset() -> void:
	is_dead = false
	current_health = max_health
	health_changed.emit(current_health, max_health)


func ratio() -> float:
	return current_health / max_health if max_health > 0.0 else 0.0
