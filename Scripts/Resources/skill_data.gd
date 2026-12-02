class_name SkillData
extends Resource
## One skill's tuning values. Edit the .tres files in res://Data/Skills/ to balance
## without touching code (the GDD's "content is data" rule).
## kind picks the behaviour in SkillComponent:
##   slash    - wind sword slash: a piercing crescent that flies forward (orc swing sheet)
##   bash     - a floating shield appears, then slams the enemies in front and stuns them
##   fireball - a bolt of fire flies forward and bursts on the first enemy it meets
##   chain    - lightning hits the nearest enemy, then jumps to others close to it (chain_count)

@export var id: StringName = &""
@export var display_name: String = ""
@export_enum("slash", "bash", "fireball", "chain") var kind: String = "slash"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var price: int = 0                  # 0 = you start with it; > 0 is sold in the shop
@export var cooldown: float = 6.0
@export var unlock_level: int = 2
@export var damage_multiplier: float = 1.0  # times weapon damage
@export var range_px: float = 36.0          # bash reach; slash and fireball max travel distance
@export var stun_time: float = 0.0
@export var projectile_speed: float = 240.0 # slash and fireball
@export var chain_count: int = 3            # chain: extra enemies the bolt jumps to after the first
@export var chain_range: float = 90.0       # chain: max distance of each jump (range_px = first target)
