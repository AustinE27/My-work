extends Node

## SkillDatabase — a central registry of Skill resources referenced by name.

var _skills: Dictionary = {}  # name (String) -> Skill


func _ready() -> void:
	_register_all()


func _register(name: String, damage: int, target: String,
		min_hits: int = 1, max_hits: int = 1, cooldown: int = 1,
		description: String = "") -> void:
	var s := Skill.new()
	s.name = name
	s.damage = damage
	s.type = "NO TYPE"
	s.target = target
	s.min_hits = min_hits
	s.max_hits = max_hits
	s.cooldown = cooldown
	s.description = description
	_skills[name] = s


func _register_all() -> void:
	_register("Stab",       25, "single", 1, 1, 1, "Quick single-target jab.")
	_register("Slash",      25, "single", 1, 1, 1, "Slashing strike.")
	_register("Bash",       25, "single", 1, 1, 1, "Heavy blunt strike.")
	_register("Shock",      25, "single", 1, 1, 1, "Electrical shock.")
	_register("Rapid Stab", 25, "single", 1, 4, 1, "Stabs 1-4 times.")
	_register("Scream",     50, "all",    1, 1, 1, "Shrieks at every enemy.")
	_register("Cleave",     50, "all",    1, 1, 1, "Wide slashing sweep.")
	_register("Fire Sling", 50, "single", 1, 1, 1, "Lobs fire at a target.")
	_register("Acid Spray", 25, "all",    1, 1, 1, "Sprays acid at every enemy.")
	_register("Stalk",      50, "all",    1, 1, 1, "Menacing presence hits every foe.")
	_register("Nightmare",  75, "single", 1, 1, 1, "Drags one foe into a nightmare.")
	_register("Flurry",     50, "single", 2, 4, 1, "Strikes 2-4 times.")
	_register("Pierce",     75, "single", 1, 1, 1, "Powerful piercing strike.")
	_register("Smash",      75, "single", 1, 1, 1, "Crushing blunt blow.")
	_register("Thrust",     75, "single", 1, 1, 1, "Decisive slashing thrust.")


func get_skill(name: String) -> Skill:
	return _skills.get(name, null)


func has_skill(name: String) -> bool:
	return _skills.has(name)
