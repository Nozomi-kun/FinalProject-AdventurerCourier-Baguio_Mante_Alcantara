class_name EnemyStats
extends Resource
## Tuning values for one enemy type. Edit the .tres files in res://Data/Enemies/
## to balance fights without touching code.

@export var id: StringName = &"goblin_raider"
@export var display_name: String = "Goblin Raider"
@export_group("Combat")
@export var max_health: float = 30.0
@export var damage: float = 8.0
@export var move_speed: float = 75.0
@export var attack_range: float = 14.0   # how far in front of the enemy the swing lands
@export var windup_time: float = 0.35    # visible warning before the strike
@export var cooldown: float = 1.2        # pause after an attack before the next one
@export var knockback_force: float = 100.0
@export var hurt_time: float = 0.2       # stagger after taking a hit
## Attack-sheet frames during which the hitbox is live (Orc sheets: 3-4; the bandit sheet: 1-2).
@export var strike_first_frame: int = 3
@export var strike_last_frame: int = 4
@export_group("Rewards")
@export var xp_reward: int = 8
@export var gold_min: int = 3
@export var gold_max: int = 6
@export_group("Art")
@export var sheet_root: String = "res://Assets/Art/Enemies/Orc1"
@export var sheet_folder_prefix: String = "Orc1"
@export var sheet_file_prefix: String = "orc1"
## Optional single 32x32 sheet laid out like Player.png (see EnemyAnimations.build_single).
## When set it replaces the Orc folder sheets above.
@export_file("*.png") var single_sheet: String = ""
## Optional folder of one-strip-per-action sheets (wolf_idle.png, wolf_walk.png, wolf_attack.png,
## wolf_hurt.png, wolf_death.png: 64x64 cells, 4 frames, rows up/left/right/down). When set it
## replaces the Orc folder sheets above. Used by the wolves (see EnemyAnimations._build_strips).
@export_dir var strip_sheet_dir: String = ""
@export var strip_file_prefix: String = "wolf"
## Optional hand-built sheet layout for bosses (see EnemyAnimations): &"golem" or &"final_boss".
## When set it replaces every sheet setting above.
@export var art_layout: StringName = &""
## How high above the enemy's origin its health bar floats (tall bosses need more).
@export var health_bar_offset: float = 22.0
