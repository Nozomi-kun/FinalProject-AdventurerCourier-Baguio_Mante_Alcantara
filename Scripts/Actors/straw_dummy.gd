class_name StrawDummy
extends StaticBody2D
## Training target. It reuses the combat components (HealthComponent + Hurtbox), so the
## player's existing AttackHitbox damages it like any enemy, with no special case in player.gd.
## It joins the "enemies" group so auto-aim and skills can target it too.

signal destroyed(dummy: StrawDummy)

@export var max_health: float = 24.0  # two 12-damage sword hits (GDD starter sword)
@export var wobble_angle: float = 0.22  # radians the scarecrow leans when struck

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _health: HealthComponent = $HealthComponent
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _body_shape: CollisionShape2D = $CollisionShape2D

var _hit_tween: Tween


func _ready() -> void:
	# Children are ready before this script, so HealthComponent already reset to its default;
	# set our value and reset again (same pattern as Enemy).
	_health.max_health = max_health
	_health.reset()
	_health.damaged.connect(_on_damaged)
	_health.died.connect(_on_died)
	_hurtbox.hit_received.connect(_on_hit_received)
	add_to_group("enemies")


# Duck-typed entry point used by SkillComponent (Whirlwind, Shield Bash...).
func take_damage(amount: float, source_position: Vector2 = Vector2.ZERO) -> void:
	_health.take_damage(amount, source_position)


func _on_hit_received(damage: float, source_position: Vector2, _knockback: float, _stun_time: float) -> void:
	_health.take_damage(damage, source_position)  # a dummy ignores knockback; it just wobbles


func _on_damaged(_amount: float, source_position: Vector2) -> void:
	AudioManager.play_sfx(&"dummy_hit")
	var lean: float = signf(global_position.x - source_position.x)
	if is_zero_approx(lean):
		lean = 1.0
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	# The sprite's origin is at the dummy's feet, so rotating it tips it around the base.
	_sprite.rotation = lean * wobble_angle
	_sprite.modulate = Color(1.8, 1.8, 1.8)
	_hit_tween = create_tween().set_parallel(true)
	_hit_tween.tween_property(_sprite, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.12)


func _on_died() -> void:
	_hurtbox.enabled = false
	remove_from_group("enemies")
	_body_shape.set_deferred("disabled", true)
	_spawn_dust()
	destroyed.emit(self)
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	var fade: Tween = create_tween()
	fade.tween_property(_sprite, "modulate:a", 0.0, 0.25)
	fade.tween_callback(queue_free)


# GDD FX-03: dust puff on defeat. Built from code so there is no extra art to import.
func _spawn_dust() -> void:
	var puff: CPUParticles2D = CPUParticles2D.new()
	puff.one_shot = true
	puff.amount = 12
	puff.lifetime = 0.5
	puff.explosiveness = 1.0
	puff.direction = Vector2.UP
	puff.spread = 180.0
	puff.gravity = Vector2.ZERO
	puff.initial_velocity_min = 20.0
	puff.initial_velocity_max = 45.0
	puff.scale_amount_min = 1.5
	puff.scale_amount_max = 3.0
	puff.color = Color(0.85, 0.78, 0.6, 0.9)
	puff.position = position + Vector2(0.0, -10.0)
	puff.finished.connect(puff.queue_free)
	# Deferred: dying happens inside a physics callback, and the puff must outlive this node.
	get_parent().add_child.call_deferred(puff)
	puff.set_deferred("emitting", true)
