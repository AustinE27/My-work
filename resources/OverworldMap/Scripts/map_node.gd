class_name MapNode
extends Node2D
## Represents a single interactive node on the overworld map
## Handles visual state transitions, input detection, and node metadata

# ============================================================================
# SIGNALS
# ============================================================================

signal clicked(node: MapNode)
signal hovered(node: MapNode)
signal unhovered(node: MapNode)
signal state_changed(node: MapNode, new_state: NodeState)

# ============================================================================
# ENUMS
# ============================================================================

enum NodeState {
	NORMAL,
	SELECTED,
	DEFEATED
}

enum NodeType {
	ENEMY,
	BOSS,
	SHOP,
	EVENT
}

# ============================================================================
# CONSTANTS
# ============================================================================

const COLLISION_RADIUS: float = 48.0

# ============================================================================
# PUBLIC VARIABLES
# ============================================================================

var node_type: NodeType = NodeType.ENEMY
var node_index: int = 0
var is_boss: bool = false

# ============================================================================
# PRIVATE VARIABLES
# ============================================================================

var _current_state: NodeState = NodeState.NORMAL
var _sprite: Sprite2D = null
var _area: Area2D = null
var _collision: CollisionShape2D = null
var _is_interactable: bool = true

var _textures: Dictionary = {
	NodeState.NORMAL: null,
	NodeState.SELECTED: null,
	NodeState.DEFEATED: null
}

# ============================================================================
# INITIALIZATION
# ============================================================================

func initialize(
	pos: Vector2,
	boss: bool,
	normal_tex: Texture2D,
	selected_tex: Texture2D,
	defeated_tex: Texture2D
) -> void:
	## Initialize the node with position and textures
	## Must be called after node is added to scene tree
	
	position = pos
	is_boss = boss
	node_type = NodeType.BOSS if boss else NodeType.ENEMY
	
	_textures[NodeState.NORMAL] = normal_tex
	_textures[NodeState.SELECTED] = selected_tex
	_textures[NodeState.DEFEATED] = defeated_tex
	
	# Perform setup now that we have textures
	_validate_configuration()
	_setup_sprite()
	_setup_input_detection()
	_apply_state(NodeState.NORMAL)


func reinitialize_textures(
	boss: bool,
	normal_tex: Texture2D,
	selected_tex: Texture2D,
	defeated_tex: Texture2D
) -> void:
	## Swap the textures after initialize().  Used when the overworld
	## retroactively converts an enemy node into a shop/event node.
	is_boss = boss
	node_type = NodeType.BOSS if boss else NodeType.ENEMY
	_textures[NodeState.NORMAL] = normal_tex
	_textures[NodeState.SELECTED] = selected_tex
	_textures[NodeState.DEFEATED] = defeated_tex
	_apply_state(_current_state)

# ============================================================================
# GODOT LIFECYCLE
# ============================================================================

func _ready() -> void:
	## Ready is called when added to tree, but we do setup in initialize()
	pass

func _exit_tree() -> void:
	if _area:
		if _area.input_event.is_connected(_on_area_input_event):
			_area.input_event.disconnect(_on_area_input_event)
		if _area.mouse_entered.is_connected(_on_mouse_entered):
			_area.mouse_entered.disconnect(_on_mouse_entered)
		if _area.mouse_exited.is_connected(_on_mouse_exited):
			_area.mouse_exited.disconnect(_on_mouse_exited)

# ============================================================================
# SETUP METHODS
# ============================================================================

func _validate_configuration() -> void:
	if not _textures[NodeState.NORMAL]:
		push_error("[MapNode] Missing normal texture for node at index %d" % node_index)
	if not _textures[NodeState.SELECTED]:
		push_error("[MapNode] Missing selected texture for node at index %d" % node_index)
	if not _textures[NodeState.DEFEATED]:
		push_error("[MapNode] Missing defeated texture for node at index %d" % node_index)

func _setup_sprite() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	_sprite.scale = Vector2(3.0, 3.0)
	add_child(_sprite)

func _setup_input_detection() -> void:
	_area = Area2D.new()
	_collision = CollisionShape2D.new()
	
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = COLLISION_RADIUS
	_collision.shape = shape
	
	_area.add_child(_collision)
	add_child(_area)
	
	var input_connection := _area.input_event.connect(_on_area_input_event)
	var enter_connection := _area.mouse_entered.connect(_on_mouse_entered)
	var exit_connection := _area.mouse_exited.connect(_on_mouse_exited)
	
	if input_connection != OK:
		push_error("[MapNode] Failed to connect input_event signal")
	if enter_connection != OK:
		push_error("[MapNode] Failed to connect mouse_entered signal")
	if exit_connection != OK:
		push_error("[MapNode] Failed to connect mouse_exited signal")

# ============================================================================
# PUBLIC API
# ============================================================================

func set_state(new_state: NodeState) -> void:
	if new_state == _current_state:
		return
	
	_apply_state(new_state)
	state_changed.emit(self, new_state)

func get_state() -> NodeState:
	return _current_state

func set_interactable(enabled: bool) -> void:
	_is_interactable = enabled
	
	if _area:
		_area.input_pickable = enabled
	
	if _sprite:
		_sprite.modulate.a = 1.0 if enabled else 0.5

func is_defeated() -> bool:
	return _current_state == NodeState.DEFEATED

# ============================================================================
# PRIVATE METHODS
# ============================================================================

func _apply_state(new_state: NodeState) -> void:
	_current_state = new_state
	
	if not _sprite:
		return
	
	match new_state:
		NodeState.NORMAL:
			_sprite.texture = _textures[NodeState.NORMAL]
		NodeState.SELECTED:
			_sprite.texture = _textures[NodeState.SELECTED]
		NodeState.DEFEATED:
			_sprite.texture = _textures[NodeState.DEFEATED]

# ============================================================================
# INPUT HANDLERS
# ============================================================================

func _on_area_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int
) -> void:
	if not _is_interactable:
		return
	
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(self)

func _on_mouse_entered() -> void:
	if not _is_interactable:
		return
	
	if _current_state == NodeState.NORMAL:
		_apply_state(NodeState.SELECTED)
	
	hovered.emit(self)

func _on_mouse_exited() -> void:
	if not _is_interactable:
		return
	
	if _current_state == NodeState.SELECTED:
		_apply_state(NodeState.NORMAL)
	
	unhovered.emit(self)
