class_name LightningBolt
extends Node2D
## A jagged lightning arc between two world points that flashes and fades. Purely visual:
## SkillComponent applies the damage. Spawn with LightningBolt.spawn(parent, from, to).

const SEGMENT_LENGTH: float = 10.0   # px per zig-zag piece
const JITTER: float = 5.0            # max sideways offset of each bend
const LIFETIME: float = 0.28
const CORE_COLOR: Color = Color(1.0, 1.0, 0.85)
const GLOW_COLOR: Color = Color(0.45, 0.7, 1.0)

var _points: PackedVector2Array = PackedVector2Array()
var _age: float = 0.0


static func spawn(parent: Node, from: Vector2, to: Vector2) -> void:
	var bolt := LightningBolt.new()
	bolt.z_index = 6
	parent.add_child(bolt)  # the parent is the y-sorted level node; points are in world space
	bolt._build(from, to)


func _build(from: Vector2, to: Vector2) -> void:
	var direction: Vector2 = to - from
	var pieces: int = maxi(2, int(direction.length() / SEGMENT_LENGTH))
	var side: Vector2 = direction.normalized().orthogonal()
	_points.append(from)
	for i: int in range(1, pieces):
		_points.append(from.lerp(to, float(i) / float(pieces)) + side * randf_range(-JITTER, JITTER))
	_points.append(to)
	# Built in world space: this node sits at the origin of its parent.
	global_position = Vector2.ZERO


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _points.size() < 2:
		return
	var alpha: float = 1.0 - _age / LIFETIME
	# Re-roll the bends a little each frame so the arc crackles instead of sitting still.
	var live: PackedVector2Array = _points.duplicate()
	for i: int in range(1, live.size() - 1):
		live[i] += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	draw_polyline(live, Color(GLOW_COLOR, 0.45 * alpha), 5.0)
	draw_polyline(live, Color(CORE_COLOR, alpha), 1.5)
