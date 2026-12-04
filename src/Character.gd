class_name Character
extends Resource

## Example values: "MM", "JV", "ST", "CK", "CM", "FK", "SG".
@export var id: String = ""

## Display name.
@export var name: String = "Character"

## Base stats (level 1 values)
@export var health: int = 10
@export var damage: int = 10
@export var defense: int = 0

## Weakness. Placeholder until weakness system is implemented.
@export var weakness: String = "placeholder"

## Progression
@export var level: int = 1
@export var total_exp: int = 0

## Per-character leveling multiplier. Applied as:
##     stat_at_level(L) = base_stat * (1 + (L - 1) * level_multiplier)
@export var level_multiplier: float = 0.6428

## Keys are ints (levels), values are Strings (skill name as defined in SkillDatabase).
@export var learnset: Dictionary = {}


# =============================================================================
# RUNTIME HELPERS
# =============================================================================

func max_health_at_level() -> int:
	return int(round(float(health) * (1.0 + float(level - 1) * level_multiplier)))


func damage_at_level() -> int:
	return int(round(float(damage) * (1.0 + float(level - 1) * level_multiplier)))


func defense_at_level() -> int:
	return int(round(float(defense) * (1.0 + float(level - 1) * level_multiplier)))


## Returns skill names that have been unlocked at the current level.
func unlocked_skills() -> Array:
	var out: Array = []
	for lvl in learnset.keys():
		if int(lvl) <= level:
			out.append(String(learnset[lvl]))
	return out
