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
