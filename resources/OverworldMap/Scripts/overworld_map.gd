extends Node2D

# ============================================================================
# CONSTANTS
# ============================================================================

const MIN_COLUMNS: int    = 3
const MAX_COLUMNS: int    = 7
const MAX_LANES: int      = 4
const NODE_SPACING_Y: int = 120
const START_X: int        = 150
const CENTER_Y: int       = 382

const MIN_SPACING_X: float = 90.0
const MAX_SPACING_X: float = 200.0

const PATH_COLOR_INACTIVE: Color = Color(0.4, 0.3, 0.2, 0.3)
const PATH_COLOR_ACTIVE:   Color = Color(0.2, 0.15, 0.1, 1.0)
const PATH_COLOR_LOCKED:   Color = Color(0.2, 0.2, 0.2, 0.15)
const PATH_WIDTH: float = 5.0

const BATTLE_SCENE: String = "res://src/battle.tscn"
const SHOP_SCENE:   String = "res://src/shop.tscn"
const EVENT_SCENE:  String = "res://src/event.tscn"

# ============================================================================
# PRELOADED RESOURCES — NODE TEXTURES
# ============================================================================

const ENEMY_NORMAL:   Texture2D = preload("res://sprites/Map/EnemyMapIcon_Normal.png")
const ENEMY_SELECTED: Texture2D = preload("res://sprites/Map/EnemyMapIcon_Selected.png")
const ENEMY_DEFEATED: Texture2D = preload("res://sprites/Map/EnemyMapIcon_Defeated.png")

const BOSS_NORMAL:   Texture2D = preload("res://sprites/Map/BossMapIcon_Normal.png")
const BOSS_SELECTED: Texture2D = preload("res://sprites/Map/BossMapIcon_Selected.png")
const BOSS_DEFEATED: Texture2D = preload("res://sprites/Map/BossMapIcon_Defeated.png")

const SHOP_NORMAL:   Texture2D = preload("res://sprites/Map/ShopMapIcon_Normal.png")
const SHOP_SELECTED: Texture2D = preload("res://sprites/Map/ShopMapIcon_Selected.png")
const SHOP_DEFEATED: Texture2D = preload("res://sprites/Map/ShopMapIcon_Defeated.png")

const EVENT_NORMAL:   Texture2D = preload("res://sprites/Map/EventMapIcon_Normal.png")
const EVENT_SELECTED: Texture2D = preload("res://sprites/Map/EventMapIcon_Selected.png")
const EVENT_DEFEATED: Texture2D = preload("res://sprites/Map/EventMapIcon_Defeated.png")

# ============================================================================
# EXPORTS
# ============================================================================

@export_group("Generation Settings")
@export_range(MIN_COLUMNS, MAX_COLUMNS) var column_count: int = 5
@export var enable_debug_logging: bool = false

@export_group("Path Appearance")
@export var path_color_inactive: Color = PATH_COLOR_INACTIVE
@export var path_color_active:   Color = PATH_COLOR_ACTIVE
@export var path_color_locked:   Color = PATH_COLOR_LOCKED
@export var path_width: float = PATH_WIDTH

# ============================================================================
# PRIVATE VARIABLES
# ============================================================================

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _nodes: Array[MapNode] = []
var _columns: Array        = []
var _edges: Dictionary     = {}
var _in_edges: Dictionary  = {}
var _segment_map: Dictionary = {}
var _locked_nodes: Dictionary = {}
var _pending_choice: Dictionary = {}

# Node-type map (node_index -> String in {"enemy","boss","shop","event"})
var _node_types: Dictionary = {}

func _ready() -> void:
	# Derive a deterministic seed per act so acts are regenerated consistently.
	_rng.seed = GameManager.map_seed + GameManager.current_act * 1000
	print("[OverworldMap] _ready: map_seed=%d act=%d rng.seed=%d rng.state=%d" % [
		GameManager.map_seed, GameManager.current_act, _rng.seed, _rng.state])
	generate_map()
	_restore_state()

func generate_map() -> void:
	_clear_map()
	_build_map()
	_assign_node_types()
	_apply_node_textures()
	_create_path_segments()
	_setup_progression_logic()
	if enable_debug_logging:
		_debug_print_map()

# ============================================================================
# MAP BUILDING
# ============================================================================

func _clear_map() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.queue_free()
	for seg in _segment_map.values():
		if is_instance_valid(seg):
			seg.queue_free()
	_nodes.clear()
	_columns.clear()
	_edges.clear()
	_in_edges.clear()
	_segment_map.clear()
	_locked_nodes.clear()
	_pending_choice.clear()
	_node_types.clear()

func _build_map() -> void:
	var total_cols: int = column_count + 2

	var lane_counts: Array[int] = []
	lane_counts.resize(total_cols)
	lane_counts[0] = 1
	lane_counts[total_cols - 1] = 1

	var in_split: bool = false
	for col in range(1, total_cols - 1):
		if in_split:
			lane_counts[col] = 1
			in_split = false
		else:
			if _rng.randi() % 2 == 0:
				lane_counts[col] = _rng.randi_range(2, MAX_LANES)
				in_split = true
			else:
				lane_counts[col] = 1

	var vp_width: float   = get_viewport_rect().size.x
	var usable: float     = vp_width - 2.0 * START_X
	var gaps: int         = total_cols - 1
	var spacing_x: float  = clampf(usable / gaps, MIN_SPACING_X, MAX_SPACING_X)
	var boss_x: float = vp_width - START_X

	for col in range(total_cols):
		_columns.append([])
		var x: float = boss_x if col == total_cols - 1 else START_X + col * spacing_x
		var lane_count: int = lane_counts[col]
		var is_boss_col: bool = (col == total_cols - 1)

		for lane in range(lane_count):
			var y: float = CENTER_Y
			if lane_count > 1:
				y = CENTER_Y - (lane_count - 1) * NODE_SPACING_Y * 0.5 + lane * NODE_SPACING_Y
			var pos: Vector2 = Vector2(x, y)
			var node: MapNode
			if is_boss_col:
				node = _make_node(pos, true)
				_node_types[node.node_index] = "boss"
			else:
				node = _make_node(pos, false)
				# defaults to enemy, may be re-typed later
				_node_types[node.node_index] = "enemy"
			_columns[col].append(node)
			_nodes.append(node)
			_edges[node]    = []
			_in_edges[node] = []

	for col in range(total_cols - 1):
		var from_col: Array = _columns[col]
		var to_col:   Array = _columns[col + 1]

		if from_col.size() == 1 and to_col.size() == 1:
			_add_edge(from_col[0], to_col[0])
		elif from_col.size() == 1:
			for dest in to_col:
				_add_edge(from_col[0], dest)
		else:
			for src in from_col:
				_add_edge(src, to_col[0])

# ── Assign shop / event types ─────────────────────────────────────────────────
#
# Replaces a subset of enemy nodes with shops and events. The first node
# (starting node) and the boss node are never re-typed.
func _assign_node_types() -> void:
	# Build list of eligible candidates (exclude first column and boss column).
	var candidates: Array[MapNode] = []
	for col_idx in range(1, _columns.size() - 1):
		for node in _columns[col_idx]:
			candidates.append(node)

	# Shuffle deterministically using the seeded _rng.  Array.shuffle() uses
	# the GLOBAL randi() generator, not _rng, which would pick different
	# shop/event positions every time the player returned to the overworld
	# from a battle or event even though the rest of the layout was stable.
	_shuffle_in_place(candidates)

	var shop_count: int = _rng.randi_range(1, 3)
	var event_count: int = _rng.randi_range(1, 3)

	var assigned: int = 0
	for node in candidates:
		if shop_count > 0:
			_node_types[node.node_index] = "shop"
			shop_count -= 1
			assigned += 1
			continue
		if event_count > 0:
			_node_types[node.node_index] = "event"
			event_count -= 1
			assigned += 1
			continue
		if shop_count == 0 and event_count == 0:
			break

	# Debug: print where shops and events ended up this generation.
	var shop_indices: Array = []
	var event_indices: Array = []
	for idx in _node_types.keys():
		if _node_types[idx] == "shop": shop_indices.append(idx)
		elif _node_types[idx] == "event": event_indices.append(idx)
	shop_indices.sort()
	event_indices.sort()
	print("[OverworldMap] shops=%s events=%s (rng.state now %d)" % [
		shop_indices, event_indices, _rng.state])


func _apply_node_textures() -> void:
	for node in _nodes:
		var t: String = _node_types.get(node.node_index, "enemy")
		match t:
			"enemy":
				node.reinitialize_textures(false, ENEMY_NORMAL, ENEMY_SELECTED, ENEMY_DEFEATED)
			"boss":
				node.reinitialize_textures(true, BOSS_NORMAL, BOSS_SELECTED, BOSS_DEFEATED)
			"shop":
				node.reinitialize_textures(false, SHOP_NORMAL, SHOP_SELECTED, SHOP_DEFEATED)
			"event":
				node.reinitialize_textures(false, EVENT_NORMAL, EVENT_SELECTED, EVENT_DEFEATED)


# ── Helpers ──────────────────────────────────────────────────────────────────

func _add_edge(from_node: MapNode, to_node: MapNode) -> void:
	if not _edges[from_node].has(to_node):
		_edges[from_node].append(to_node)
	if not _in_edges[to_node].has(from_node):
		_in_edges[to_node].append(from_node)


func _make_node(pos: Vector2, is_boss: bool) -> MapNode:
	var node: MapNode = MapNode.new()
	add_child(node)
	node.z_index = 2
	# Temporarily initialize with enemy textures; _apply_node_textures will swap them.
	node.initialize(pos, is_boss, ENEMY_NORMAL, ENEMY_SELECTED, ENEMY_DEFEATED)
	node.node_index = _nodes.size()
	node.clicked.connect(_on_node_clicked)
	node.state_changed.connect(_on_node_state_changed)
	return node


func _create_path_segments() -> void:
	for from_node in _edges.keys():
		for to_node in _edges[from_node]:
			var key: String = _edge_key(from_node, to_node)
			if _segment_map.has(key):
				continue
			var seg: Line2D = Line2D.new()
			seg.width          = path_width
			seg.default_color  = path_color_inactive
			seg.joint_mode     = Line2D.LINE_JOINT_ROUND
			seg.begin_cap_mode = Line2D.LINE_CAP_ROUND
			seg.end_cap_mode   = Line2D.LINE_CAP_ROUND
			seg.antialiased    = true
			seg.z_index        = 1
			seg.add_point(from_node.position)
			seg.add_point(to_node.position)
			seg.visible = true
			add_child(seg)
			_segment_map[key] = seg


func _setup_progression_logic() -> void:
	for node in _nodes:
		node.set_interactable(false)
	if _columns.size() > 0 and _columns[0].size() > 0:
		_columns[0][0].set_interactable(true)


# ============================================================================
# STATE RESTORATION — replays visits when returning from a scene
# ============================================================================

func _restore_state() -> void:
	for idx in GameManager.defeated_nodes:
		if idx >= 0 and idx < _nodes.size():
			var node: MapNode = _nodes[idx]
			_resolve_choice(node)
			node.set_state(MapNode.NodeState.DEFEATED)
			_on_node_defeated(node)


# ============================================================================
# INPUT HANDLING
# ============================================================================

func _on_node_clicked(node: MapNode) -> void:
	if enable_debug_logging:
		print("[OverworldMap] Clicked node %d (%s)" % [
			node.node_index, _node_types.get(node.node_index, "enemy")])

	match node.get_state():
		MapNode.NodeState.NORMAL, MapNode.NodeState.SELECTED:
			_enter_node(node)


func _on_node_state_changed(node: MapNode, new_state: MapNode.NodeState) -> void:
	if enable_debug_logging:
		print("[OverworldMap] Node %d -> %s" % [
			node.node_index, MapNode.NodeState.keys()[new_state]])


# ============================================================================
# SCENE TRANSITION BY NODE TYPE
# ============================================================================

func _enter_node(node: MapNode) -> void:
	GameManager.current_battle_node = node.node_index
	var node_type: String = _node_types.get(node.node_index, "enemy")

	GameManager.is_boss_fight = (node_type == "boss")
	GameManager.current_node_type = node_type

	# Derive act-progress (0 = first column, 1 = boss column).
	var total_cols: int = _columns.size()
	var col_of_node: int = _column_of(node)
	var progress: float = 0.0
	if total_cols > 1:
		progress = float(col_of_node) / float(total_cols - 1)
	GameManager.act_progress = progress

	match node_type:
		"enemy", "boss":
			get_tree().change_scene_to_file(BATTLE_SCENE)
		"shop":
			get_tree().change_scene_to_file(SHOP_SCENE)
		"event":
			get_tree().change_scene_to_file(EVENT_SCENE)


func _column_of(node: MapNode) -> int:
	for c in range(_columns.size()):
		if _columns[c].has(node):
			return c
	return 0


# ============================================================================
# PROGRESSION
# ============================================================================

func _on_node_defeated(node: MapNode) -> void:
	var successors: Array = _edges.get(node, [])
	if successors.size() == 0:
		return

	for dest in successors:
		_paint_segment(node, dest, path_color_active)

	if successors.size() == 1:
		_unlock_node(successors[0])
	else:
		for dest in successors:
			_unlock_node(dest)
		for dest in successors:
			var siblings: Array = successors.filter(func(s): return s != dest)
			_pending_choice[dest] = siblings


func _unlock_node(node: MapNode) -> void:
	if _locked_nodes.has(node):
		return
	node.set_interactable(true)
	if enable_debug_logging:
		print("[OverworldMap] Unlocked node %d" % node.node_index)


# ============================================================================
# BRANCH LOCKING
# ============================================================================

func _resolve_choice(chosen: MapNode) -> void:
	if not _pending_choice.has(chosen):
		return
	var siblings: Array = _pending_choice[chosen]
	_pending_choice.erase(chosen)
	for sibling in siblings:
		_pending_choice.erase(sibling)
		_lock_branch(sibling)


func _lock_branch(root: MapNode) -> void:
	if _locked_nodes.has(root):
		return

	_locked_nodes[root] = true
	root.set_interactable(false)
	_pending_choice.erase(root)

	if enable_debug_logging:
		print("[OverworldMap] Locked node %d" % root.node_index)

	for pred in _in_edges.get(root, []):
		_paint_segment(pred, root, path_color_locked)

	for succ in _edges.get(root, []):
		if _all_predecessors_locked(succ):
			_lock_branch(succ)


func _all_predecessors_locked(node: MapNode) -> bool:
	for pred in _in_edges.get(node, []):
		if not _locked_nodes.has(pred):
			return false
	return true


# ============================================================================
# HELPERS
# ============================================================================

func _paint_segment(from_node: MapNode, to_node: MapNode, color: Color) -> void:
	var key: String = _edge_key(from_node, to_node)
	if _segment_map.has(key):
		_segment_map[key].default_color = color


func _edge_key(a: MapNode, b: MapNode) -> String:
	return "%d:%d" % [a.node_index, b.node_index]


func _shuffle_in_place(arr: Array) -> void:
	## Fisher-Yates shuffle using the seeded _rng (NOT the global randi()),
	## so shop/event placement is stable across scene reloads for a given
	## map seed + act combination.
	var n: int = arr.size()
	for i in range(n - 1, 0, -1):
		var j: int = _rng.randi() % (i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# ============================================================================
# DEBUG
# ============================================================================

func _debug_print_map() -> void:
	print("[OverworldMap] === Layout ===")
	for col in range(_columns.size()):
		var idxs: Array = _columns[col].map(func(n): return n.node_index)
		print("  Col %d (%d lanes): %s" % [col, _columns[col].size(), idxs])
	print("[OverworldMap] === Node Types ===")
	for idx in _node_types.keys():
		print("  Node %d: %s" % [idx, _node_types[idx]])


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://src/main_menu.tscn")
