class_name Enemy extends Resource

## Unique id (e.g. "Pumpkling", "Pumpkling(L)", "JackOLantern")
@export var id: String = ""

@export var name: String = "Enemy"

## Sprite texture.
@export var texture: Texture = null

## Number of horizontal frames in the sprite sheet
@export var frame_count: int = 1

## Pixel size of a single frame (assumed square)
@export var frame_size: int = 32

@export var health: int = 10
@export var damage: int = 10
@export var defense: int = 0

## Weakness — placeholder for now
@export var weakness: String = "placeholder"

## Exp reward
@export var exp_reward: int = 20

## Targeting AI profile
@export var ai_profile: String = "random"

## List of skill names this enemy knows
@export var skills: Array[String] = []

## Probability an enemy will try to pick a skill over a generic attack
@export_range(0.0, 1.0) var skill_use_chance: float = 0.5
