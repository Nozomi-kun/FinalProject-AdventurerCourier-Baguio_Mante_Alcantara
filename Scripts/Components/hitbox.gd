class_name Hitbox
extends Area2D
## A damage area that is switched on only for a few frames of an attack.
## Each activation hits every target at most once, so one swing never damages twice.
## Layers: player hitbox mask = 3 (enemy hurtboxes), enemy hitbox mask = 2 (player hurtbox).

signal hit_landed(hurtbox: Hurtbox)

@export var damage: float = 10.0
@export var knockback: float = 100.0  # push speed in px/s; a short, decaying shove
@export var stun_time: float = 0.0

var active: bool = false
var _already_hit: Array[Hurtbox] = []


func _ready() -> void:
	monitoring = false
	monitorable = false  # a hitbox is never itself a target
	area_entered.connect(_on_area_entered)


func activate() -> void:
	if active:
		return
	active = true
	_already_hit.clear()
	# Overlaps that already exist when monitoring turns on are reported as area_entered.
	set_deferred("monitoring", true)


func deactivate() -> void:
	active = false
	set_deferred("monitoring", false)


func _on_area_entered(area: Area2D) -> void:
	var target: Hurtbox = area as Hurtbox
	if target == null or _already_hit.has(target):
		return
	_already_hit.append(target)
	# The attacker is the hitbox's parent, so knockback pushes away from the attacker.
	var attacker: Node2D = get_parent() as Node2D
	var origin: Vector2 = attacker.global_position if attacker != null else global_position
	target.receive_hit(damage, origin, knockback, stun_time)
	hit_landed.emit(target)
