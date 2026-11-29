class_name BanditCaptain
extends Enemy
## Garrick Vane, Level 2 mini-boss (GDD): a Road Bandit with a charge attack every 8 s.
## The charge reuses the base class's chase hook (_process_chase) so the state machine, hurt
## handling, death and knockback all stay in enemy.gd. It is telegraphed (stand still + tint)
## so a dodge roll (0.25 s i-frames) beats it.

const CHARGE_INTERVAL: float = 8.0
const CHARGE_SPEED: float = 150.0
const CHARGE_TIME: float = 0.5
const CHARGE_DAMAGE: float = 20.0
const CHARGE_TELEGRAPH: float = 0.45
const CHARGE_MIN_DISTANCE: float = 48.0  # closer than this he just swings

enum Charge { NONE, TELEGRAPH, DASH }

var _charge: Charge = Charge.NONE
var _charge_cooldown: float = CHARGE_INTERVAL
var _charge_time_left: float = 0.0
var _charge_dir: Vector2 = Vector2.RIGHT


func _physics_process(delta: float) -> void:
	# Only counts down while actually chasing, so he never charges from a stagger or dormancy.
	if state == State.CHASE and _charge == Charge.NONE:
		_charge_cooldown = maxf(_charge_cooldown - delta, 0.0)
	# A hit (HURT) or death mid-charge cancels it cleanly.
	if _charge != Charge.NONE and state != State.CHASE:
		_end_charge()
	super._physics_process(delta)


# Called by Enemy._physics_process while in CHASE; the returned vector is the movement.
func _process_chase() -> Vector2:
	var delta: float = get_physics_process_delta_time()
	match _charge:
		Charge.TELEGRAPH:
			_charge_time_left -= delta
			if _charge_time_left <= 0.0:
				_start_dash()
			return Vector2.ZERO
		Charge.DASH:
			_charge_time_left -= delta
			if _charge_time_left <= 0.0:
				_end_charge()
				return Vector2.ZERO
			return _charge_dir * CHARGE_SPEED
	if _charge_cooldown <= 0.0 and _target_alive():
		var to_target: Vector2 = _target.global_position - global_position
		if to_target.length() > CHARGE_MIN_DISTANCE:
			_begin_telegraph(to_target)
			return Vector2.ZERO
	return super._process_chase()


func _begin_telegraph(to_target: Vector2) -> void:
	_charge = Charge.TELEGRAPH
	_charge_time_left = CHARGE_TELEGRAPH
	_charge_dir = to_target.normalized()  # locked now, so sidestepping or rolling avoids it
	_face(_charge_dir)
	_play("idle")
	_anim.modulate = Color(1.4, 0.7, 0.6)


func _start_dash() -> void:
	_charge = Charge.DASH
	_charge_time_left = CHARGE_TIME
	_anim.modulate = Color.WHITE
	_hitbox.damage = CHARGE_DAMAGE * damage_mult  # the charge scales with the quest too
	_hitbox.position = _charge_dir * 10.0 + Vector2(0.0, 2.0)
	_hitbox.activate()
	AudioManager.play_sfx(&"dodge", 2.0, 0.6)  # a deep rush of air for the charge
	_face(_charge_dir)
	_play("run")


func _end_charge() -> void:
	if _charge == Charge.NONE:
		return
	_charge = Charge.NONE
	_charge_cooldown = CHARGE_INTERVAL
	_hitbox.deactivate()
	_hitbox.damage = scaled_damage()  # back to the normal swing damage
	_anim.modulate = Color.WHITE
