class_name EnemyAnimations
extends RefCounted
## Builds a SpriteFrames from the Pixel Crawler enemy sheets at runtime, so adding an enemy
## is "set the sheet folder in EnemyStats" instead of hand-cutting hundreds of frames.
## Every sheet is 64x64 cells; each row is one direction.

const CELL: int = 64
const DIRECTIONS: Array[String] = ["down", "up", "left", "right"]  # row order in the sheets
# action -> [folder suffix, file suffix, frame count, fps, loops]
const ACTIONS: Dictionary = {
	"idle": ["idle", "idle", 4, 6.0, true],
	"run": ["run", "run", 8, 10.0, true],
	"attack": ["attack", "attack", 8, 10.0, false],
	"hurt": ["hurt", "hurt", 6, 10.0, false],
	"death": ["death", "death", 8, 9.0, false],
}

# Strip layout (wolves): one sheet per action, 4 frames each. NOTE the row order differs from the
# Orc sheets (DIRECTIONS above): up, left, right, down. Right is its own row, so no flipping.
const STRIP_ROWS: Array[String] = ["up", "left", "right", "down"]
# action -> [file suffix, frame count, fps, loops]; "run" is the wolf's walk cycle.
const STRIP_ACTIONS: Dictionary = {
	"idle": ["idle", 4, 6.0, true],
	"run": ["walk", 4, 12.0, true],
	"attack": ["attack", 4, 10.0, false],
	"hurt": ["hurt", 4, 12.0, false],
	"death": ["death", 4, 8.0, false],
}

static var _cache: Dictionary = {}  # sheet root -> SpriteFrames, shared by every enemy of that type


# Single-sheet layout (Player.png style, 32x32 cells). Each action: [row per direction in
# DIRECTIONS order (down, up, left, right), first column, frame count, fps, loops].
# Rows 10-12 are the mirrored side rows added for the left facing.
const SINGLE_CELL: int = 32
const SINGLE_ACTIONS: Dictionary = {
	"idle": [[0, 2, 10, 1], 0, 6, 6.0, true],
	"run": [[3, 5, 11, 4], 0, 6, 10.0, true],
	"attack": [[6, 8, 12, 7], 0, 4, 10.0, false],
	"hurt": [[9, 9, 9, 9], 0, 2, 8.0, false],
	"death": [[9, 9, 9, 9], 1, 3, 7.0, false],
}


static func build(stats: EnemyStats) -> SpriteFrames:
	if stats.art_layout != &"":
		var layout_key: String = "layout:%s" % stats.art_layout
		if not _cache.has(layout_key):
			_cache[layout_key] = _build_boss(stats.art_layout)
		return _cache[layout_key]
	var key: String = stats.single_sheet if stats.single_sheet != "" else (stats.strip_sheet_dir if stats.strip_sheet_dir != "" else stats.sheet_root)
	if _cache.has(key):
		return _cache[key]
	if stats.strip_sheet_dir != "":
		_cache[key] = _build_strips(stats)
		return _cache[key]
	if stats.single_sheet != "":
		_cache[key] = _build_single(stats.single_sheet)
		return _cache[key]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for action: String in ACTIONS:
		var spec: Array = ACTIONS[action]
		var path: String = "%s/%s_%s/%s_%s_full.png" % [stats.sheet_root, stats.sheet_folder_prefix,
				spec[0], stats.sheet_file_prefix, spec[1]]
		var texture: Texture2D = load(path) as Texture2D
		if texture == null:
			push_warning("EnemyAnimations: missing sheet %s" % path)
			continue
		for row in DIRECTIONS.size():
			var anim_name: String = "%s_%s" % [action, DIRECTIONS[row]]
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, float(spec[3]))
			frames.set_animation_loop(anim_name, bool(spec[4]))
			for col in int(spec[2]):
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2(col * CELL, row * CELL, CELL, CELL)
				frames.add_frame(anim_name, atlas)
	_cache[key] = frames
	return frames


static func _build_single(path: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var texture: Texture2D = load(path) as Texture2D
	if texture == null:
		push_warning("EnemyAnimations: missing sheet %s" % path)
		return frames
	for action: String in SINGLE_ACTIONS:
		var spec: Array = SINGLE_ACTIONS[action]
		var rows: Array = spec[0]
		for dir_index in DIRECTIONS.size():
			var anim_name: String = "%s_%s" % [action, DIRECTIONS[dir_index]]
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, float(spec[3]))
			frames.set_animation_loop(anim_name, bool(spec[4]))
			for i in int(spec[2]):
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2((int(spec[1]) + i) * SINGLE_CELL, int(rows[dir_index]) * SINGLE_CELL, SINGLE_CELL, SINGLE_CELL)
				frames.add_frame(anim_name, atlas)
	return frames


static func _build_strips(stats: EnemyStats) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for action: String in STRIP_ACTIONS:
		var spec: Array = STRIP_ACTIONS[action]
		var path: String = "%s/%s_%s.png" % [stats.strip_sheet_dir, stats.strip_file_prefix, spec[0]]
		var texture: Texture2D = load(path) as Texture2D
		if texture == null:
			push_warning("EnemyAnimations: missing sheet %s" % path)
			continue
		for row in STRIP_ROWS.size():
			var anim_name: String = "%s_%s" % [action, STRIP_ROWS[row]]
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, float(spec[2]))
			frames.set_animation_loop(anim_name, bool(spec[3]))
			for col in int(spec[1]):
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2(col * CELL, row * CELL, CELL, CELL)
				frames.add_frame(anim_name, atlas)
	return frames


# ---- boss sheets ---------------------------------------------------------------------------
const BOSS_DIR: String = "res://Assets/Art/Enemies/Bosses"
# Row order in the sheets (checked against the art: back view, face side, front view).
# Golem (walk, attack): up, left, down, right.
const GOLEM_ROWS: Array[String] = ["up", "left", "down", "right"]
# The final boss's idle and swipe sheets use the standard DIRECTIONS order, but its walk and stomp
# sheets were drawn in a different one: up, left, right, down. Using DIRECTIONS for those made the
# boss show its back while walking toward the player (and swapped up/down).
const BOSS_WALK_ROWS: Array[String] = ["up", "left", "right", "down"]


static func _boss_texture(file: String) -> Texture2D:
	var texture: Texture2D = load("%s/%s" % [BOSS_DIR, file]) as Texture2D
	if texture == null:
		push_warning("EnemyAnimations: missing boss sheet %s" % file)
	return texture


# Adds one animation made of `count` cells taken from `row` of `texture`. `pad_top` grows the
# frame upward so 64x64 cells line up with the golem's taller 64x96 attack cells (feet stay put).
static func _add_boss_anim(frames: SpriteFrames, anim_name: String, texture: Texture2D, cell: Vector2i,
		row: int, first: int, count: int, fps: float, loops: bool, pad_top: int = 0) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loops)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2((first + i) * cell.x, row * cell.y, cell.x, cell.y)
		if pad_top > 0:
			atlas.margin = Rect2(0, pad_top, 0, pad_top)
		frames.add_frame(anim_name, atlas)


static func _build_boss(layout: StringName) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	if layout == &"golem":
		var walk: Texture2D = _boss_texture("golem-walk.png")
		var atk: Texture2D = _boss_texture("golem-atk.png")
		var die: Texture2D = _boss_texture("golem-die.png")
		for row in GOLEM_ROWS.size():
			var d: String = GOLEM_ROWS[row]
			_add_boss_anim(frames, "idle_" + d, walk, Vector2i(64, 64), row, 0, 1, 4.0, true, 32)
			_add_boss_anim(frames, "run_" + d, walk, Vector2i(64, 64), row, 0, 7, 7.0, true, 32)
			_add_boss_anim(frames, "attack_" + d, atk, Vector2i(64, 96), row, 0, 7, 10.0, false)
			_add_boss_anim(frames, "hurt_" + d, walk, Vector2i(64, 64), row, 1, 1, 8.0, false, 32)
			_add_boss_anim(frames, "death_" + d, die, Vector2i(64, 64), 0, 0, 7, 8.0, false, 32)
	elif layout == &"final_boss":
		var idle: Texture2D = _boss_texture("BossEnemy_idle.png")
		var walk: Texture2D = _boss_texture("BossEnemy_walk.png")
		var swipe: Texture2D = _boss_texture("BossEnemy_swipe.png")
		var stomp: Texture2D = _boss_texture("BossEnemy_stomp.png")
		for row in DIRECTIONS.size():
			var d: String = DIRECTIONS[row]
			_add_boss_anim(frames, "idle_" + d, idle, Vector2i(64, 64), row, 0, 7, 6.0, true)
			_add_boss_anim(frames, "attack_" + d, swipe, Vector2i(64, 64), row, 0, 10, 14.0, false)
			_add_boss_anim(frames, "hurt_" + d, idle, Vector2i(64, 64), row, 0, 1, 8.0, false)
			_add_boss_anim(frames, "death_" + d, idle, Vector2i(64, 64), row, 0, 1, 4.0, false)
		for row in BOSS_WALK_ROWS.size():
			var d: String = BOSS_WALK_ROWS[row]
			_add_boss_anim(frames, "run_" + d, walk, Vector2i(64, 64), row, 0, 10, 10.0, true)
			_add_boss_anim(frames, "stomp_" + d, stomp, Vector2i(64, 64), row, 0, 13, 12.0, false)
	elif layout == &"skeleton":
		_build_skeleton(frames)
	else:
		push_warning("EnemyAnimations: unknown art layout '%s'" % layout)
	return frames


# The skeleton sheets are a single right-facing strip per action (frames of different widths),
# so every direction shares the same frames and Enemy flips the sprite for "left". Each frame is
# padded into one 64x37 cell with the body in the middle and the feet on the bottom, so the
# skeleton never jumps when the animation changes and flipping keeps it on the same spot.
const SK_DIR: String = "res://Assets/Art/Enemies/SkeletonSide"
const SK_CELL: Vector2i = Vector2i(64, 37)
const SK_BODY_X: int = 21  # where a frame's left edge goes inside the cell (puts the body at the middle)
# action -> [file, frame width, frame height, frame count, first frame, fps, loops]
const SK_ACTIONS: Dictionary = {
	"idle": ["skeleton_idle.png", 24, 32, 11, 0, 8.0, true],
	"run": ["skeleton_walk.png", 22, 33, 13, 0, 13.0, true],
	"attack": ["skeleton_attack.png", 43, 37, 18, 0, 16.0, false],
	"hurt": ["skeleton_hit.png", 30, 32, 5, 0, 16.0, false],
	"death": ["skeleton_dead.png", 33, 32, 15, 0, 12.0, false],
}


static func _build_skeleton(frames: SpriteFrames) -> void:
	for action: String in SK_ACTIONS:
		var spec: Array = SK_ACTIONS[action]
		var texture: Texture2D = load("%s/%s" % [SK_DIR, spec[0]]) as Texture2D
		if texture == null:
			push_warning("EnemyAnimations: missing skeleton sheet %s" % spec[0])
			continue
		var w: int = spec[1]
		var h: int = spec[2]
		for d: String in DIRECTIONS:
			var anim_name: String = "%s_%s" % [action, d]
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, float(spec[5]))
			frames.set_animation_loop(anim_name, bool(spec[6]))
			for i in int(spec[3]):
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2((int(spec[4]) + i) * w, 0, w, h)
				atlas.margin = Rect2(SK_BODY_X, SK_CELL.y - h, SK_CELL.x - w, SK_CELL.y - h)
				frames.add_frame(anim_name, atlas)
