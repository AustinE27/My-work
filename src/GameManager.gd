extends Node

## Tracks game state between scene transitions.

# ----- Leveling -----
const LEVEL_THRESHOLDS: Array[int] = [
	100, 250, 450, 750, 1250, 1950, 2850, 3900, 5100, 6350, 7650, 9000, 10450, 11950, 13450
]

# ----- Map / run state -----
var map_seed: int = 0
var defeated_nodes: Array[int] = []
var current_act: int = 1          # 1, 2, or 3
var act_progress: float = 0.0     # 0.0 (start) .. 1.0 (boss)

# ----- Party -----
var party: Array = []             # Array of Character
const PARTY_MAX: int = 5
var party_current_hp: Dictionary = {}

# ----- Battle transition state -----
var current_battle_node: int = -1
var current_node_type: String = "enemy"   # enemy | boss | shop | event
var is_boss_fight: bool = false

# ----- Items -----
const MAX_ITEMS: int = 5
var items: Array = []   # item slot placeholders

# ----- Gold -----
var gold: int = 0


func start_new_game() -> void:
	map_seed = randi()
	defeated_nodes.clear()
	current_battle_node = -1
	current_node_type = "enemy"
	is_boss_fight = false
	current_act = 1
	act_progress = 0.0
	party.clear()
	party_current_hp.clear()
	items.clear()
	gold = 0


func on_battle_won() -> void:
	if current_battle_node >= 0 and not defeated_nodes.has(current_battle_node):
		defeated_nodes.append(current_battle_node)
	current_battle_node = -1
	is_boss_fight = false


func on_node_cleared() -> void:
	## Non-combat "clear" (shop exit, event leave). Same as on_battle_won without
	## the boss flag semantics — just records the node as visited.
	if current_battle_node >= 0 and not defeated_nodes.has(current_battle_node):
		defeated_nodes.append(current_battle_node)
	current_battle_node = -1


func advance_act() -> void:
	current_act += 1
	defeated_nodes.clear()
	act_progress = 0.0


# ----- Party helpers -----

func set_initial_party(characters: Array) -> void:
	## Accepts an array of Character resources, makes duplicates for the run.
	party.clear()
	party_current_hp.clear()
	for c in characters:
		if c is Character:
			var dup: Character = c.duplicate(true) as Character
			party.append(dup)
			party_current_hp[party.size() - 1] = dup.max_health_at_level()


func restore_party_full_hp() -> void:
	## Called after a battle ends successfully
	for i in range(party.size()):
		var c: Character = party[i] as Character
		party_current_hp[i] = c.max_health_at_level()


func recruit_character(ch: Character) -> bool:
	## Adds a Character to the party if there's room. Used by future events
	if party.size() >= PARTY_MAX:
		return false
	var dup: Character = ch.duplicate(true) as Character
	party.append(dup)
	party_current_hp[party.size() - 1] = dup.max_health_at_level()
	return true


# ----- Item helpers -----

func add_item(item: Dictionary) -> bool:
	if items.size() >= MAX_ITEMS:
		return false
	items.append(item)
	return true


# ----- Leveling helpers -----

static func level_from_xp(total_exp: int) -> int:
	var lvl: int = 1
	for i in range(LEVEL_THRESHOLDS.size()):
		if total_exp >= LEVEL_THRESHOLDS[i]:
			lvl = i + 2
	return clampi(lvl, 1, 15)


## Returns the average level of the party
func party_average_level() -> int:
	if party.is_empty():
		return 1
	var total: int = 0
	for c in party:
		if c is Character:
			total += (c as Character).total_exp
	var avg_xp: int = int(total / party.size())
	return level_from_xp(avg_xp)


## Returns the "target" level for the current act and progress
func act_expected_level(act: int, progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	match act:
		1: return 1.0 + p * 6.0      # 1 → 7
		2: return 7.0 + p * 5.0      # 7 → 12
		3: return 12.0 + p * 3.0     # 12 → 15 (soft guide only)
		_: return 1.0


## Per-kill XP award, scaled against the current act and party progress
func scaled_xp_for_kill(base_reward: int, act: int, progress: float) -> int:
	if act == 3:
		return int(round(float(base_reward) * 2.0))

	var expected: float = act_expected_level(act, progress)
	var actual: int = party_average_level()
	var scale: float = clampf(1.0 + (expected - float(actual)) * 0.4, 0.3, 2.5)
	return int(round(float(base_reward) * scale))
