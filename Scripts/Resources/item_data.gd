class_name ItemData
extends Resource
## One buyable item (GDD: items are data, not code). Weapons set damage, armor sets defense,
## supplies heal. Add a new item by creating another .tres and listing it in GameState.ITEM_PATHS.

enum Category { WEAPON, ARMOR, SUPPLY }

@export var id: StringName = &""
@export var display_name: String = ""
@export var category: Category = Category.WEAPON
@export var price: int = 0
@export var gem_price: int = 0    # 0 = bought with gold; above 0 = bought with gems
@export var damage: float = 0.0   # weapons
@export var defense: float = 0.0  # armor
@export var heal: float = 0.0     # supplies
@export_multiline var description: String = ""
@export var icon: Texture2D
@export_range(0, 6) var tier: int = 0  # 1-6 = metal tier (Rowan's sprite look); 0 = starter gear
