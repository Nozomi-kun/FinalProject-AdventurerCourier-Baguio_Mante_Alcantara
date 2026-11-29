class_name QuestData
extends Resource
## One delivery quest shown on the Quest Board. Pure data: the board, the briefing and the
## level loader all read from here, so a new quest is a new .tres and no new code.

@export var id: StringName = &""
@export var title: String = ""
@export var destination: String = ""
@export_enum("Easy", "Normal", "Hard") var difficulty: String = "Easy"
@export_multiline var description: String = ""
## Mira's briefing, shown as dialogue after Accept.
@export var briefing: PackedStringArray = PackedStringArray()
@export var reward_gold: int = 0
@export var reward_xp: int = 0
@export var repeat_gold: int = 0
@export var repeat_xp: int = 0
@export var bonuses: PackedStringArray = PackedStringArray()
## Quest that must be completed once before this one appears unlocked.
@export var unlock_after: StringName = &""
## Level scene to load on Depart. Empty = the road is not built yet.
@export_file("*.tscn") var scene_path: String = ""
