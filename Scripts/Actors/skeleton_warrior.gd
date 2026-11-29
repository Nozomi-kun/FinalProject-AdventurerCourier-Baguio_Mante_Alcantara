class_name SkeletonWarrior
extends Enemy
## Skeleton Warrior (GDD): slow, heavy hitter that claws out of the ground when its ambush
## fires. While rising it stays in the base class's DORMANT state, which already ignores
## damage (take_damage returns early) and keeps the hurtbox off, so the "1 s invulnerable
## rise" costs no extra state. Everything after the rise is plain Enemy behaviour.

const RISE_TIME: float = 1.0
const RISE_DEPTH: float = 10.0  # px the sprite starts below its final position

var _rising: bool = false


func activate() -> void:
	if state != State.DORMANT or _rising:
		return
	_rising = true
	AudioManager.play_sfx(&"skeleton_aggro")  # the moan covers the 1 s rise
	visible = true
	_anim.modulate.a = 0.0
	_anim.position.y = RISE_DEPTH
	_anim.play("idle_down")
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(_anim, "modulate:a", 1.0, RISE_TIME)
	tween.tween_property(_anim, "position:y", 0.0, RISE_TIME)
	await tween.finished
	if not is_inside_tree():
		return  # the level changed while we were rising
	super.activate()
