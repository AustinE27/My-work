class_name DamageType
extends RefCounted

const NONE: String       = "NO TYPE"
const PIERCING: String   = "piercing"
const SLASHING: String   = "slashing"
const BLUNT: String      = "blunt"
const FIRE: String       = "fire"
const ELECTRIC: String   = "electric"
const POISON: String     = "poison"
const PSYCHIC: String    = "psychic"


const ALL: Array[String] = [
	NONE, PIERCING, SLASHING, BLUNT, FIRE, ELECTRIC, POISON, PSYCHIC,
]

static func is_weak_to(attack_type: String, target_weakness: String) -> bool:
	if attack_type == "" or target_weakness == "":
		return false
	if attack_type == NONE or target_weakness == "placeholder":
		return false
	return attack_type.to_lower() == target_weakness.to_lower()
