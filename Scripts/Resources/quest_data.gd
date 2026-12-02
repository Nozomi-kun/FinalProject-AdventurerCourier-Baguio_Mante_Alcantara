class_name QuestData
extends Resource
## One delivery quest shown on the Quest Board. Pure data: the board, the briefing and the
## level loader all read from here, so a new quest is a new .tres and no new code.

@export var id: StringName = &""
@export var title: String = ""
@export var destination: String = ""
@export_enum("Easy", "Normal", "Hard", "Brutal", "Nightmare") var difficulty: String = "Easy"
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

@export_group("Difficulty")
## Multipliers applied to every enemy in this quest's level (EnemyStats stay untouched, so the
## same Goblin is a pushover in Level 1 and a real threat in Level 4). 1.0 = the base stats.
@export_range(0.5, 3.0, 0.05) var enemy_health_mult: float = 1.0
@export_range(0.5, 3.0, 0.05) var enemy_damage_mult: float = 1.0
@export_range(0.5, 2.0, 0.05) var enemy_speed_mult: float = 1.0
## Extra regular enemies added to EVERY ambush zone of this quest (copies of the zone's own
## non-boss enemies), so later stages feel more crowded. 0 = the level exactly as built.
@export_range(0, 12) var extra_enemies_per_zone: int = 0
@export_group("Gear check")
## Metal tier (ItemData.tier: 0 starter, 1 Bronze ... 6 Celestial) the quest is balanced around.
## The Quest Board compares these with what Rowan wears and nudges him towards Bram's shop.
@export_range(0, 6) var recommended_weapon_tier: int = 0
@export_range(0, 6) var recommended_armor_tier: int = 0
@export_range(0, 3) var recommended_potions: int = 0
