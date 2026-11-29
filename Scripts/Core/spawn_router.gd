class_name SpawnRouter
extends RefCounted
## Remembers WHERE the player should appear after the next scene change.
## Scenes can't pass arguments through change_scene_to_file(), so the scene we leave sets
## `next_spawn` and the scene we enter reads it once in _ready() via consume().
## Static, so it needs no autoload and survives the scene swap.

static var next_spawn: StringName = &""


# Returns the requested spawn id and clears it, so a later plain visit (e.g. New Game from
# the menu) falls back to the scene's default spawn instead of reusing a stale id.
static func consume() -> StringName:
	var id: StringName = next_spawn
	next_spawn = &""
	return id
