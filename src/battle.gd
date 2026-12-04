extends Control

# =============================================================================
# CONSTANTS
# =============================================================================

const SPRITES_DIR: String = "res://sprites/Characters/"
const ENEMY_DIR:   String = "res://src/character_stats/enemy/"

const BATTLEFIELD_W: float = 320.0
const BATTLEFIELD_H: float = 240.0

const PARTY_MAX_SIZE: int    = 5
const PARTY_CENTER_X: float  = BATTLEFIELD_W * 0.5
const PARTY_CENTER_Y: float  = BATTLEFIELD_H * 0.75
const PARTY_STEP_X: float    = 28.0

const ENEMY_CENTER_X: float = BATTLEFIELD_W * 0.5
const ENEMY_Y: float        = 80.0
const ENEMY_STEP_X: float   = 28.0

const MARKER_TEX_PATH: String = "res://sprites/Misc/EnemyAttackMarker.png"

# Enemy bags
const BAGS := {
	1: {
		"early": ["1x Pumpkling 1x Pumpkling(L)", "2x Pumpkling"],
		"mid":   ["1x Pumpkling(L) 2x Pumpkling", "2x Pumpkling(L)"],
		"late":  ["4x Pumpkling", "3x Pumpkling(L)"],
	},
	2: {
		"early": ["5x Pumpkling", "3x Pumpkling(L)"],
		"mid":   ["4x Pumpkling(L)", "2x Pumpkling 3x Pumpkling(L)"],
		"late":  ["4x Pumpkling(L)", "1x Pumpkling 4x Pumpkling(L)"],
	},
	3: {
		"early": ["5x Pumpkling(L)"],
		"mid":   ["5x Pumpkling(L)"],
		"late":  ["5x Pumpkling(L)"],
	},
}
const BOSS_BAGS := {
	1: ["1x JackOLantern"],
	2: ["1x JackOLantern 4x Pumpkling"],
	3: ["1x JackOLantern 4x Pumpkling(L)"],
}


# =============================================================================
# INNER CLASSES
# =============================================================================

class BattleActor:
	var is_player: bool = false
	var char_res: Character = null     # if is_player
	var enemy_res: Enemy = null        # else
	var max_hp: int = 1
	var cur_hp: int = 1
	var sprite: Node2D = null
	var alive: bool = true
	var level: int = 1
	var cooldowns: Dictionary = {}
	# Enemy-only:
	var enemy_idx: int = 0

	func name() -> String:
		if is_player: return char_res.name
		return enemy_res.name

	func weakness() -> String:
		if is_player: return char_res.weakness
		return enemy_res.weakness

	func base_damage() -> int:
		if is_player: return char_res.damage_at_level()
		return enemy_res.damage

	func defense() -> int:
		if is_player: return char_res.defense_at_level()
		return enemy_res.defense

	func take_damage(d: int) -> int:
		var dealt: int = max(1, d - defense())
		cur_hp = max(0, cur_hp - dealt)
		if cur_hp == 0:
			alive = false
		return dealt

	func tick_cooldowns() -> void:
		for k in cooldowns.keys():
			if cooldowns[k] > 0:
				cooldowns[k] -= 1

	func skill_ready(name: String) -> bool:
		return int(cooldowns.get(name, 0)) <= 0

	func start_skill_cooldown(name: String, turns: int) -> void:
		cooldowns[name] = turns


# =============================================================================
# STATE
# =============================================================================

var _party: Array = []
var _enemies: Array = []

var _pending_actions: Array = []
var _current_actor_index: int = 0
var _enemy_targets: Array = []

# UI refs
var _action_menu: Control = null
var _skill_menu: Control = null
var _status_panel: Control = null
var _enemy_status_panel: Control = null
var _end_turn_btn: Button = null
var _back_prev_btn: Button = null
var _hint_label: Label = null

# Input state
var _awaiting_target_for: Skill = null
var _awaiting_targets_multi: bool = false
var _ui_locked: bool = false

var _pending_exp: int = 0
var _turn_number: int = 1

@onready var _battlefield: Node2D = $Battlefield
@onready var _background: AnimatedSprite2D = $Battlefield/Background
@onready var _textbox: Panel = $Battlefield/Background/TextBox
@onready var _textbox_label: Label = $Battlefield/Background/TextBox/Label
@onready var _party_layer: Node2D = $Battlefield/Party
@onready var _enemy_layer: Node2D = $Battlefield/Enemies
@onready var _markers_layer: Node2D = $Battlefield/Markers


# =============================================================================
# ENTRY
# =============================================================================

signal textbox_closed

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_battlefield()
	get_viewport().physics_object_picking = true
	get_viewport().size_changed.connect(_on_viewport_resized)
	_textbox.hide()
	_build_party()
	_build_enemies()
	_init_pending_actions()
	_build_ui()
	_show_turn_banner()
	call_deferred("_begin_turn")


func _on_viewport_resized() -> void:
	_layout_battlefield()
	if _end_turn_btn:
		_end_turn_btn.position = Vector2(get_viewport_rect().size.x - 130, get_viewport_rect().size.y - 52)
	if _back_prev_btn:
		_back_prev_btn.position = Vector2(16, get_viewport_rect().size.y - 52)
	if _hint_label:
		_hint_label.position = Vector2(16, get_viewport_rect().size.y - 80)
		_hint_label.size = Vector2(get_viewport_rect().size.x - 32, 24)
	if _enemy_status_panel:
		_enemy_status_panel.position = Vector2(get_viewport_rect().size.x - 282, 12)
	if _current_actor() != null and _action_menu and _action_menu.visible:
		_show_action_menu_for_current()


func _layout_battlefield() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var sx: float = vp.x / BATTLEFIELD_W
	var sy: float = vp.y / BATTLEFIELD_H
	var s: float = min(sx, sy)
	_battlefield.scale = Vector2(s, s)
	var used_w: float = BATTLEFIELD_W * s
	var used_h: float = BATTLEFIELD_H * s
	_battlefield.position = Vector2((vp.x - used_w) * 0.5, (vp.y - used_h) * 0.5)


# =============================================================================
# SETUP
# =============================================================================

func _build_party() -> void:
	_party.clear()
	for child in _party_layer.get_children():
		child.queue_free()

	var src_party: Array = GameManager.party
	var n: int = src_party.size()
	var first_offset: float = -(float(n - 1) * 0.5) * PARTY_STEP_X
	for i in range(n):
		var ch: Character = src_party[i]
		var actor := BattleActor.new()
		actor.is_player = true
		actor.char_res = ch
		actor.level = ch.level
		actor.max_hp = ch.max_health_at_level()
		actor.cur_hp = int(GameManager.party_current_hp.get(i, actor.max_hp))
		if actor.cur_hp <= 0:
			actor.cur_hp = actor.max_hp
		var slot_x: float = PARTY_CENTER_X + first_offset + i * PARTY_STEP_X
		var node: Node2D = _make_character_sprite(
			ch.id, Vector2(slot_x, PARTY_CENTER_Y), 32.0)
		actor.sprite = node
		if node:
			_party_layer.add_child(node)
		_party.append(actor)


func _build_enemies() -> void:
	_enemies.clear()
	for child in _enemy_layer.get_children():
		child.queue_free()

	var tokens: Array = _pick_bag_tokens()

	var pack: Array = []      # Array[Enemy]
	for tok in tokens:
		var count: int = int(tok["count"])
		var id: String = String(tok["id"])
		for _k in range(count):
			var enemy_res: Enemy = _load_enemy(id)
			if enemy_res != null:
				pack.append(enemy_res)

	var total_w: float = 0.0
	for enemy_res in pack:
		total_w += max(ENEMY_STEP_X, float(enemy_res.frame_size))
	var cursor_x: float = ENEMY_CENTER_X - total_w * 0.5

	var idx: int = 0
	for enemy_res in pack:
		var actor := BattleActor.new()
		actor.is_player = false
		actor.enemy_res = enemy_res
		actor.max_hp = enemy_res.health
		actor.cur_hp = enemy_res.health
		actor.enemy_idx = idx
		actor.level = 1
		var half_w: float = float(enemy_res.frame_size) * 0.5
		var y_adjust: float = 0.0
		if enemy_res.frame_size > 32:
			y_adjust = (enemy_res.frame_size - 32) * 0.5
		var pos: Vector2 = Vector2(cursor_x + half_w, ENEMY_Y + y_adjust)
		var node: Node2D = _make_enemy_sprite(enemy_res, pos)
		actor.sprite = node
		if node:
			_enemy_layer.add_child(node)
		_enemies.append(actor)
		cursor_x += max(ENEMY_STEP_X, float(enemy_res.frame_size))
		idx += 1


func _init_pending_actions() -> void:
	_pending_actions.clear()
	for _i in range(_party.size()):
		_pending_actions.append({})



func _make_character_sprite(id: String, pos: Vector2, target_px: float) -> Node2D:
	if id == "": return null
	var tex_path := SPRITES_DIR + id + ".png"
	if not ResourceLoader.exists(tex_path): return null
	var tex: Texture2D = load(tex_path)
	return _make_spritesheet_node(tex, tex.get_height(), int(tex.get_width() / max(1, tex.get_height())), target_px, pos, 4.0)


func _make_enemy_sprite(enemy: Enemy, pos: Vector2) -> Node2D:
	if enemy.texture == null: return null
	var frame_h: int = enemy.frame_size
	return _make_spritesheet_node(enemy.texture, frame_h, max(1, enemy.frame_count), float(frame_h), pos, 2.5)


func _make_spritesheet_node(tex: Texture2D, frame_h: int, frame_count: int, target_px: float, pos: Vector2, anim_speed: float) -> Node2D:
	var out: Node2D
	if frame_count > 1:
		var anim := AnimatedSprite2D.new()
		var frames := SpriteFrames.new()
		frames.add_animation("idle")
		frames.set_animation_loop("idle", true)
		frames.set_animation_speed("idle", anim_speed)
		for i in range(frame_count):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * frame_h, 0, frame_h, frame_h)
			frames.add_frame("idle", atlas)
		anim.sprite_frames = frames
		anim.play("idle")
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		out = anim
	else:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		out = spr
	var sc: float = target_px / float(frame_h)
	out.scale = Vector2(sc, sc)
	out.position = pos
	return out


func _pick_bag_tokens() -> Array:
	var act: int = clampi(GameManager.current_act, 1, 3)
	var bag_list: Array
	if GameManager.is_boss_fight:
		bag_list = BOSS_BAGS[act]
	else:
		var phase: String = _act_phase_for(GameManager.act_progress)
		bag_list = BAGS[act][phase]

	var rng := RandomNumberGenerator.new()
	rng.seed = GameManager.map_seed + GameManager.current_battle_node * 17 + GameManager.current_act * 31
	var choice: String = bag_list[rng.randi() % bag_list.size()]
	return _parse_bag_string(choice)


func _act_phase_for(progress: float) -> String:
	if progress < 0.34: return "early"
	elif progress < 0.67: return "mid"
	return "late"


func _parse_bag_string(s: String) -> Array:
	var out: Array = []
	var parts: PackedStringArray = s.split(" ")
	var i: int = 0
	while i < parts.size():
		var a: String = parts[i]
		if a.ends_with("x") and a.length() > 1 and a.substr(0, a.length() - 1).is_valid_int():
			var cnt: int = int(a.substr(0, a.length() - 1))
			var id: String = ""
			if i + 1 < parts.size():
				id = parts[i + 1]
				i += 2
			else:
				i += 1
			out.append({"count": cnt, "id": id})
		else:
			i += 1
	return out


func _load_enemy(id: String) -> Enemy:
	var fname: String
	match id:
		"Pumpkling":      fname = "Pumpkling.tres"
		"Pumpkling(L)":   fname = "Pumpkling(L).tres"
		"JackOLantern":   fname = "JackOLanternL.tres"
		_:                fname = id + ".tres"
	var path: String = ENEMY_DIR + fname
	if not ResourceLoader.exists(path): return null
	return load(path) as Enemy


# =============================================================================
# SPRITE HOVER DETECTION
# =============================================================================

func _hookup_hover(sprite: Node2D, actor: BattleActor, is_player: bool) -> void:
	actor.sprite = sprite
	sprite.set_meta("actor_is_player", is_player)


func _actor_screen_rect(actor: BattleActor) -> Rect2:
	if actor.sprite == null or not is_instance_valid(actor.sprite):
		return Rect2()
	var frame_side: float = 32.0
	if not actor.is_player and actor.enemy_res != null:
		frame_side = float(actor.enemy_res.frame_size)
	var center_ui: Vector2 = _world_to_ui(actor.sprite.position)
	var side_ui: float = frame_side * _battlefield.scale.x
	return Rect2(center_ui - Vector2(side_ui, side_ui) * 0.5, Vector2(side_ui, side_ui))


var _hovered_actor: BattleActor = null

func _process(_delta: float) -> void:
	if _ui_locked:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var hit: BattleActor = _pick_actor_at(mouse)
	if hit != _hovered_actor:
		if _hovered_actor != null:
			if _hovered_actor.is_player:
				_show_status_panel(_current_actor())
			else:
				_hide_enemy_status_panel()
		_hovered_actor = hit
		if hit != null:
			if hit.is_player:
				_show_status_panel(hit)
			else:
				_show_enemy_status_panel(hit)


func _pick_actor_at(mouse_pos: Vector2) -> BattleActor:
	for e in _enemies:
		if not e.alive or e.sprite == null or not e.sprite.visible:
			continue
		if _actor_screen_rect(e).has_point(mouse_pos):
			return e
	for p in _party:
		if not p.alive or p.sprite == null or not p.sprite.visible:
			continue
		if _actor_screen_rect(p).has_point(mouse_pos):
			return p
	return null


func _unhandled_input(event: InputEvent) -> void:
	if _ui_locked:
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not (mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT):
		return
	var hit: BattleActor = _pick_actor_at(mb.position)
	if hit == null or hit.is_player or not hit.alive:
		return
	if _awaiting_target_for != null or _awaiting_plain_attack_flag:
		_commit_single_target(hit)
		get_viewport().set_input_as_handled()


var _awaiting_plain_attack_flag: bool = false


# =============================================================================
# UI BUILD
# =============================================================================

func _build_ui() -> void:
	var ui: CanvasLayer = $UI

	_status_panel = Panel.new()
	_status_panel.name = "StatusPanel"
	_status_panel.position = Vector2(12, 12)
	_status_panel.size = Vector2(270, 64)
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_bg := StyleBoxFlat.new()
	sp_bg.bg_color = Color(0.1, 0.08, 0.05, 0.9)
	sp_bg.border_color = Color(0.9, 0.82, 0.5, 1)
	sp_bg.set_border_width_all(2)
	_status_panel.add_theme_stylebox_override("panel", sp_bg)
	ui.add_child(_status_panel)

	var sp_name := Label.new()
	sp_name.name = "NameLbl"
	sp_name.position = Vector2(10, 4)
	sp_name.size = Vector2(180, 18)
	sp_name.add_theme_color_override("font_color", Color(1, 0.95, 0.75, 1))
	sp_name.add_theme_font_size_override("font_size", 14)
	_status_panel.add_child(sp_name)

	var sp_lvl := Label.new()
	sp_lvl.name = "LvlLbl"
	sp_lvl.position = Vector2(196, 4)
	sp_lvl.size = Vector2(70, 18)
	sp_lvl.add_theme_color_override("font_color", Color(0.95, 0.95, 0.55, 1))
	sp_lvl.add_theme_font_size_override("font_size", 13)
	sp_lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_panel.add_child(sp_lvl)

	var hp_bg := ColorRect.new()
	hp_bg.name = "HPBG"
	hp_bg.position = Vector2(10, 24)
	hp_bg.size = Vector2(250, 10)
	hp_bg.color = Color(0.1, 0.02, 0.02, 1)
	_status_panel.add_child(hp_bg)

	var hp_fill := ColorRect.new()
	hp_fill.name = "HPFill"
	hp_fill.position = Vector2(10, 24)
	hp_fill.size = Vector2(250, 10)
	hp_fill.color = Color(0.1, 0.85, 0.15, 1)
	_status_panel.add_child(hp_fill)

	var hp_lbl := Label.new()
	hp_lbl.name = "HPLbl"
	hp_lbl.position = Vector2(10, 34)
	hp_lbl.size = Vector2(250, 14)
	hp_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	hp_lbl.add_theme_font_size_override("font_size", 10)
	_status_panel.add_child(hp_lbl)

	var wk_lbl := Label.new()
	wk_lbl.name = "WkLbl"
	wk_lbl.position = Vector2(10, 46)
	wk_lbl.size = Vector2(250, 14)
	wk_lbl.add_theme_color_override("font_color", Color(0.85, 0.7, 0.95, 1))
	wk_lbl.add_theme_font_size_override("font_size", 10)
	_status_panel.add_child(wk_lbl)

	# --- Enemy status panel (hovered enemies) ---
	_enemy_status_panel = _build_enemy_status_panel(ui)

	# --- Action menu (dynamically positioned above current actor) ---
	_action_menu = Panel.new()
	_action_menu.name = "ActionMenu"
	_action_menu.size = Vector2(220, 44)
	_action_menu.visible = false
	var am_bg := StyleBoxFlat.new()
	am_bg.bg_color = Color(0.07, 0.05, 0.03, 0.93)
	am_bg.border_color = Color(1, 0.85, 0.4, 1)
	am_bg.set_border_width_all(2)
	_action_menu.add_theme_stylebox_override("panel", am_bg)
	ui.add_child(_action_menu)

	var am_hbox := HBoxContainer.new()
	am_hbox.position = Vector2(6, 6)
	am_hbox.size = Vector2(208, 32)
	am_hbox.add_theme_constant_override("separation", 4)
	_action_menu.add_child(am_hbox)

	for a in [["Attack", "attack"], ["Skill", "skill"], ["Item", "item"]]:
		var b := Button.new()
		b.text = a[0]
		b.custom_minimum_size = Vector2(66, 32)
		b.add_theme_font_size_override("font_size", 14)
		if a[1] == "item":
			b.disabled = true
			b.tooltip_text = "Items not yet available"
		else:
			b.pressed.connect(_on_action_button.bind(String(a[1])))
		am_hbox.add_child(b)

	# --- Skill menu ---
	_skill_menu = Panel.new()
	_skill_menu.name = "SkillMenu"
	_skill_menu.size = Vector2(300, 220)
	_skill_menu.visible = false
	var sm_bg := StyleBoxFlat.new()
	sm_bg.bg_color = Color(0.07, 0.05, 0.03, 0.95)
	sm_bg.border_color = Color(1, 0.85, 0.4, 1)
	sm_bg.set_border_width_all(2)
	_skill_menu.add_theme_stylebox_override("panel", sm_bg)
	ui.add_child(_skill_menu)

	# --- End Turn button ---
	_end_turn_btn = Button.new()
	_end_turn_btn.text = "End Turn"
	_end_turn_btn.position = Vector2(get_viewport_rect().size.x - 130, get_viewport_rect().size.y - 52)
	_end_turn_btn.size = Vector2(114, 36)
	_end_turn_btn.disabled = true
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	ui.add_child(_end_turn_btn)

	# --- Back to previous party member button ---
	_back_prev_btn = Button.new()
	_back_prev_btn.text = "← Prev"
	_back_prev_btn.position = Vector2(16, get_viewport_rect().size.y - 52)
	_back_prev_btn.size = Vector2(80, 36)
	_back_prev_btn.disabled = true
	_back_prev_btn.pressed.connect(_on_back_prev_pressed)
	ui.add_child(_back_prev_btn)

	# --- Hint label ---
	_hint_label = Label.new()
	_hint_label.position = Vector2(16, get_viewport_rect().size.y - 80)
	_hint_label.size = Vector2(get_viewport_rect().size.x - 32, 24)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.add_theme_font_size_override("font_size", 14)
	ui.add_child(_hint_label)


func _build_enemy_status_panel(ui: CanvasLayer) -> Control:
	var p := Panel.new()
	p.name = "EnemyStatusPanel"
	p.position = Vector2(get_viewport_rect().size.x - 282, 12)
	p.size = Vector2(270, 54)
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.03, 0.03, 0.9)
	bg.border_color = Color(0.95, 0.4, 0.35, 1)
	bg.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", bg)
	ui.add_child(p)

	var name_lbl := Label.new()
	name_lbl.name = "NameLbl"
	name_lbl.position = Vector2(10, 4)
	name_lbl.size = Vector2(250, 18)
	name_lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.8, 1))
	name_lbl.add_theme_font_size_override("font_size", 14)
	p.add_child(name_lbl)

	var hp_bg := ColorRect.new()
	hp_bg.name = "HPBG"
	hp_bg.position = Vector2(10, 24)
	hp_bg.size = Vector2(250, 10)
	hp_bg.color = Color(0.1, 0.02, 0.02, 1)
	p.add_child(hp_bg)

	var hp_fill := ColorRect.new()
	hp_fill.name = "HPFill"
	hp_fill.position = Vector2(10, 24)
	hp_fill.size = Vector2(250, 10)
	hp_fill.color = Color(0.95, 0.4, 0.25, 1)
	p.add_child(hp_fill)

	var hp_lbl := Label.new()
	hp_lbl.name = "HPLbl"
	hp_lbl.position = Vector2(10, 36)
	hp_lbl.size = Vector2(250, 14)
	hp_lbl.add_theme_font_size_override("font_size", 10)
	hp_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	p.add_child(hp_lbl)

	var wk_lbl := Label.new()
	wk_lbl.name = "WkLbl"
	wk_lbl.position = Vector2(140, 36)
	wk_lbl.size = Vector2(130, 14)
	wk_lbl.add_theme_font_size_override("font_size", 10)
	wk_lbl.add_theme_color_override("font_color", Color(0.9, 0.75, 1, 1))
	p.add_child(wk_lbl)

	return p


# =============================================================================
# STATUS PANEL UPDATES
# =============================================================================

func _show_status_panel(actor: BattleActor) -> void:
	if actor == null or not actor.alive:
		_status_panel.visible = false
		return
	_status_panel.visible = true
	var n: Label = _status_panel.get_node("NameLbl")
	var l: Label = _status_panel.get_node("LvlLbl")
	var hp_fill: ColorRect = _status_panel.get_node("HPFill")
	var hp_lbl: Label = _status_panel.get_node("HPLbl")
	var wk_lbl: Label = _status_panel.get_node("WkLbl")
	n.text = actor.name()
	l.text = "Lv %d" % actor.level
	var pct: float = float(actor.cur_hp) / float(max(1, actor.max_hp))
	hp_fill.size.x = 250.0 * clampf(pct, 0.0, 1.0)
	hp_fill.color = _hp_color(pct)
	hp_lbl.text = "HP %d / %d" % [actor.cur_hp, actor.max_hp]
	wk_lbl.text = "Weakness: %s" % actor.weakness()


func _show_enemy_status_panel(actor: BattleActor) -> void:
	if actor == null or not actor.alive:
		_enemy_status_panel.visible = false
		return
	_enemy_status_panel.visible = true
	var n: Label = _enemy_status_panel.get_node("NameLbl")
	var hp_fill: ColorRect = _enemy_status_panel.get_node("HPFill")
	var hp_lbl: Label = _enemy_status_panel.get_node("HPLbl")
	var wk_lbl: Label = _enemy_status_panel.get_node("WkLbl")
	n.text = actor.name()
	var pct: float = float(actor.cur_hp) / float(max(1, actor.max_hp))
	hp_fill.size.x = 250.0 * clampf(pct, 0.0, 1.0)
	hp_lbl.text = "HP %d / %d" % [actor.cur_hp, actor.max_hp]
	wk_lbl.text = "Wk: %s" % actor.weakness()


func _hide_enemy_status_panel() -> void:
	_enemy_status_panel.visible = false


func _hp_color(pct: float) -> Color:
	if pct > 0.5:
		return Color(lerp(0.85, 0.1, (pct - 0.5) * 2.0), 0.85, 0.15, 1.0)
	return Color(0.9, lerp(0.15, 0.85, pct * 2.0), 0.1, 1.0)


# =============================================================================
# TURN BEGIN — ENEMIES PLAN FIRST
# =============================================================================

func _begin_turn() -> void:
	_plan_enemy_actions()
	_draw_enemy_markers()
	_current_actor_index = 0
	_ui_locked = false
	_advance_to_next_living_actor()


func _plan_enemy_actions() -> void:
	_enemy_targets.clear()
	var living_party_indices: Array = []
	for i in range(_party.size()):
		if _party[i].alive:
			living_party_indices.append(i)
	if living_party_indices.is_empty():
		return
	for e in _enemies:
		if not e.alive: continue
		var chosen_skill: Skill = _pick_enemy_skill(e)
		var target_party_idx: int = living_party_indices[randi() % living_party_indices.size()]
		var plan: Dictionary = {
			"enemy": e,
			"target_party": target_party_idx,
			"skill": chosen_skill,
		}
		if chosen_skill != null and chosen_skill.target == "all":
			plan["all_targets"] = living_party_indices.duplicate()
		_enemy_targets.append(plan)


func _pick_enemy_skill(e: BattleActor) -> Skill:
	if e.enemy_res == null:
		return null
	var names: Array = e.enemy_res.skills
	if names.is_empty():
		return null
	if randf() > e.enemy_res.skill_use_chance:
		return null
	var ready: Array = []
	for sname in names:
		var skill: Skill = SkillDatabase.get_skill(String(sname))
		if skill == null: continue
		if e.skill_ready(String(sname)):
			ready.append(skill)
	if ready.is_empty():
		return null
	return ready[randi() % ready.size()]


func _draw_enemy_markers() -> void:
	for child in _markers_layer.get_children():
		child.queue_free()
	var marker_tex: Texture2D = load(MARKER_TEX_PATH)
	var counts: Dictionary = {}
	for plan in _enemy_targets:
		var p: int = plan["target_party"]
		counts[p] = counts.get(p, 0)
		var stack_n: int = counts[p]
		counts[p] += 1
		var party_actor: BattleActor = _party[p]
		if party_actor.sprite == null: continue
		var marker := AnimatedSprite2D.new()
		var frames := SpriteFrames.new()
		frames.add_animation("blink")
		frames.set_animation_loop("blink", true)
		frames.set_animation_speed("blink", 3.0)
		for fi in range(3):
			var atlas := AtlasTexture.new()
			atlas.atlas = marker_tex
			atlas.region = Rect2(fi * 8, 0, 8, 8)
			frames.add_frame("blink", atlas)
		marker.sprite_frames = frames
		marker.play("blink")
		marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var base_pos: Vector2 = party_actor.sprite.position
		marker.position = base_pos + Vector2(-6 + stack_n * 9, 22)
		marker.scale = Vector2(1.2, 1.2)
		_markers_layer.add_child(marker)

		# Number label beneath marker
		var lbl := Label.new()
		lbl.text = str(plan["enemy"].enemy_idx + 1)
		lbl.position = marker.position + Vector2(-4, 6)
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		lbl.add_theme_constant_override("outline_size", 4)
		_markers_layer.add_child(lbl)


# =============================================================================
# PLAYER ACTION SELECTION
# =============================================================================

func _current_actor() -> BattleActor:
	if _current_actor_index < 0 or _current_actor_index >= _party.size():
		return null
	return _party[_current_actor_index]


func _advance_to_next_living_actor() -> void:
	while _current_actor_index < _party.size() and not _party[_current_actor_index].alive:
		_pending_actions[_current_actor_index] = {"kind": "skip"}
		_current_actor_index += 1
	if _current_actor_index >= _party.size():
		_show_action_menu_for_current()
		_update_ready_state()
		return
	_show_action_menu_for_current()
	_update_ready_state()


func _show_action_menu_for_current() -> void:
	if _skill_menu:
		_skill_menu.visible = false
	_awaiting_target_for = null
	_awaiting_plain_attack_flag = false

	var actor: BattleActor = _current_actor()
	if actor == null:
		_action_menu.visible = false
		_hint_label.text = "All actions selected — press End Turn."
		_show_status_panel(null)
		return

	var world_pos: Vector2 = actor.sprite.position
	var ui_pos: Vector2 = _world_to_ui(world_pos + Vector2(0, -18))
	var desired: Vector2 = ui_pos - Vector2(_action_menu.size.x * 0.5, _action_menu.size.y)
	_action_menu.position = _clamp_to_viewport(desired, _action_menu.size)
	_action_menu.visible = true

	_show_status_panel(actor)
	_hint_label.text = "Pick an action for %s" % actor.name()


func _world_to_ui(world_pos: Vector2) -> Vector2:
	var offset: Vector2 = _battlefield.position
	var s: Vector2 = _battlefield.scale
	return offset + world_pos * s


func _clamp_to_viewport(pos: Vector2, size: Vector2, margin: float = 4.0) -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	var x: float = clampf(pos.x, margin, max(margin, vp.x - size.x - margin))
	var y: float = clampf(pos.y, margin, max(margin, vp.y - size.y - margin))
	return Vector2(x, y)


func _on_action_button(kind: String) -> void:
	var actor: BattleActor = _current_actor()
	if actor == null: return
	match kind:
		"attack":
			_action_menu.visible = false
			_awaiting_plain_attack_flag = true
			_hint_label.text = "Click an enemy to target…"
		"skill":
			_populate_skill_menu()
			_action_menu.visible = false


func _populate_skill_menu() -> void:
	for c in _skill_menu.get_children():
		c.queue_free()

	var actor: BattleActor = _current_actor()
	var skills: Array = actor.char_res.unlocked_skills()

	var entry_h: float = 30
	var top_pad: float = 34
	var bottom_pad: float = 42
	_skill_menu.size = Vector2(300, top_pad + max(1, skills.size()) * entry_h + bottom_pad)

	# Position above the actor
	var world_pos: Vector2 = actor.sprite.position
	var ui_pos: Vector2 = _world_to_ui(world_pos + Vector2(0, -18))
	var desired_sm: Vector2 = ui_pos - Vector2(_skill_menu.size.x * 0.5, _skill_menu.size.y)
	_skill_menu.position = _clamp_to_viewport(desired_sm, _skill_menu.size)
	_skill_menu.visible = true

	var title := Label.new()
	title.text = "Skills"
	title.position = Vector2(10, 6)
	title.size = Vector2(_skill_menu.size.x - 20, 22)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.5, 1))
	_skill_menu.add_child(title)

	var y: float = top_pad
	if skills.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "(No skills learned yet)"
		none_lbl.position = Vector2(10, y)
		none_lbl.size = Vector2(_skill_menu.size.x - 20, entry_h)
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", Color(0.8, 0.75, 0.7, 1))
		_skill_menu.add_child(none_lbl)
		y += entry_h
	for sname in skills:
		var skill: Skill = SkillDatabase.get_skill(sname)
		if skill == null:
			continue
		var btn := Button.new()
		btn.position = Vector2(8, y)
		btn.size = Vector2(_skill_menu.size.x - 16, entry_h - 4)
		btn.add_theme_font_size_override("font_size", 13)
		var cd_left: int = int(actor.cooldowns.get(sname, 0))
		var label: String = sname
		if skill.target == "all":
			label += "  (all enemies)"
		elif skill.max_hits > skill.min_hits:
			label += "  (%d-%d hits)" % [skill.min_hits, skill.max_hits]
		if cd_left > 0:
			label += "  [CD %d]" % cd_left
			btn.disabled = true
		btn.text = label
		btn.pressed.connect(_on_skill_selected.bind(skill))
		_skill_menu.add_child(btn)
		y += entry_h

	var back := Button.new()
	back.text = "← Back"
	back.position = Vector2(8, _skill_menu.size.y - 34)
	back.size = Vector2(_skill_menu.size.x - 16, 26)
	back.add_theme_font_size_override("font_size", 13)
	back.pressed.connect(_on_skill_back)
	_skill_menu.add_child(back)


func _on_skill_back() -> void:
	_skill_menu.visible = false
	_show_action_menu_for_current()


func _on_skill_selected(skill: Skill) -> void:
	var actor: BattleActor = _current_actor()
	if actor == null: return
	if skill.target == "all":
		var all: Array = []
		for e in _enemies:
			if e.alive: all.append(e)
		_pending_actions[_current_actor_index] = {
			"kind": "skill", "skill": skill, "targets": all
		}
		_skill_menu.visible = false
		_hint_label.text = "%s will use %s on all enemies." % [actor.name(), skill.name]
		_current_actor_index += 1
		_advance_to_next_living_actor()
	else:
		_awaiting_target_for = skill
		_skill_menu.visible = false
		_hint_label.text = "Click an enemy to target with %s…" % skill.name


func _commit_single_target(enemy_actor: BattleActor) -> void:
	var actor: BattleActor = _current_actor()
	if actor == null: return
	if _awaiting_target_for != null:
		_pending_actions[_current_actor_index] = {
			"kind": "skill", "skill": _awaiting_target_for, "targets": [enemy_actor]
		}
		_hint_label.text = "%s → %s on %s" % [actor.name(), _awaiting_target_for.name, enemy_actor.name()]
	else:
		_pending_actions[_current_actor_index] = {
			"kind": "attack", "skill": null, "targets": [enemy_actor]
		}
		_hint_label.text = "%s → Attack %s" % [actor.name(), enemy_actor.name()]
	_awaiting_target_for = null
	_awaiting_plain_attack_flag = false
	_current_actor_index += 1
	_advance_to_next_living_actor()


func _on_back_prev_pressed() -> void:
	if _current_actor_index == 0:
		return
	_current_actor_index -= 1
	while _current_actor_index > 0 and not _party[_current_actor_index].alive:
		_current_actor_index -= 1
	_pending_actions[_current_actor_index] = {}
	_awaiting_target_for = null
	_awaiting_plain_attack_flag = false
	_show_action_menu_for_current()
	_update_ready_state()


func _update_ready_state() -> void:
	var all_set: bool = true
	for i in range(_party.size()):
		if not _party[i].alive: continue
		var a: Dictionary = _pending_actions[i]
		if a.is_empty() or not a.has("kind"):
			all_set = false
			break
	_end_turn_btn.disabled = not all_set
	# Back button: disabled if we're on first living actor or haven't moved.
	var first_living_idx: int = 0
	while first_living_idx < _party.size() and not _party[first_living_idx].alive:
		first_living_idx += 1
	_back_prev_btn.disabled = _current_actor_index <= first_living_idx


# =============================================================================
# TURN EXECUTION
# =============================================================================

func _on_end_turn_pressed() -> void:
	_ui_locked = true
	_action_menu.visible = false
	_skill_menu.visible = false
	_end_turn_btn.disabled = true
	_back_prev_btn.disabled = true
	_hint_label.text = ""
	# Clear markers
	for c in _markers_layer.get_children():
		c.queue_free()
	call_deferred("_resolve_turn")


func _resolve_turn() -> void:
	# --- Player phase ---
	for i in range(_party.size()):
		if not _party[i].alive: continue
		var action: Dictionary = _pending_actions[i]
		if action.is_empty() or action.get("kind", "skip") == "skip":
			continue
		await _execute_player_action(_party[i], action)
		if _check_battle_end():
			return

	for e in _enemies:
		if not e.alive and e.sprite and is_instance_valid(e.sprite):
			e.sprite.visible = false

	if _check_battle_end():
		return

	# --- Enemy phase ---
	for plan in _enemy_targets:
		var e: BattleActor = plan["enemy"]
		if not e.alive: continue
		var tgt_idx: int = int(plan["target_party"])
		var skill: Skill = plan.get("skill", null) as Skill
		# Re-pick targets if they've died since planning.
		var alive_indices: Array = []
		for j in range(_party.size()):
			if _party[j].alive: alive_indices.append(j)
		if alive_indices.is_empty():
			break
		if skill != null and skill.target == "all":
			await _execute_enemy_skill(e, skill, alive_indices)
		else:
			if not _party[tgt_idx].alive:
				tgt_idx = alive_indices[randi() % alive_indices.size()]
			if skill != null:
				await _execute_enemy_skill(e, skill, [tgt_idx])
			else:
				await _execute_enemy_attack(e, _party[tgt_idx])
		if _check_battle_end():
			return

	# --- End-of-turn ---
	for a in _party:
		a.tick_cooldowns()
	for e in _enemies:
		e.tick_cooldowns()
	_init_pending_actions()
	_turn_number += 1
	_show_turn_banner()
	_begin_turn()


func _execute_player_action(actor: BattleActor, action: Dictionary) -> void:
	var kind: String = action["kind"]
	if kind == "attack":
		var tgt: BattleActor = action["targets"][0]
		if not tgt.alive:
			var picked: BattleActor = _first_living_enemy()
			if picked == null: return
			tgt = picked
		await _relay("%s attacks %s!" % [actor.name(), tgt.name()])
		var dealt: int = tgt.take_damage(actor.base_damage())
		await _relay("It deals %d damage!" % dealt)
		if not tgt.alive:
			_on_enemy_defeated(tgt)
	elif kind == "skill":
		var skill: Skill = action["skill"]
		actor.start_skill_cooldown(skill.name, skill.cooldown + 1)
		var targets: Array = action["targets"]
		var hits: int = randi_range(skill.min_hits, skill.max_hits)
		await _relay("%s uses %s!" % [actor.name(), skill.name])
		if hits > 1:
			await _relay("%s strikes %d times!" % [skill.name, hits])
		for _h in range(hits):
			for tgt in targets:
				if not tgt.alive: continue
				var base_dmg: int = skill.damage + int(actor.base_damage() * 0.25)
				var dealt2: int = tgt.take_damage(base_dmg)
				if not tgt.alive:
					await _relay("%s takes %d damage and falls!" % [tgt.name(), dealt2])
					_on_enemy_defeated(tgt)
				else:
					await _relay("%s takes %d damage." % [tgt.name(), dealt2])


func _execute_enemy_attack(enemy: BattleActor, target: BattleActor) -> void:
	await _relay("%s attacks %s!" % [enemy.name(), target.name()])
	var dealt: int = target.take_damage(enemy.base_damage())
	await _relay("%s takes %d damage!" % [target.name(), dealt])
	if not target.alive:
		if target.sprite and is_instance_valid(target.sprite):
			target.sprite.visible = false
		await _relay("%s has fallen!" % target.name())


func _execute_enemy_skill(enemy: BattleActor, skill: Skill, target_indices: Array) -> void:
	enemy.start_skill_cooldown(skill.name, skill.cooldown + 1)
	var hits: int = randi_range(skill.min_hits, skill.max_hits)
	await _relay("%s uses %s!" % [enemy.name(), skill.name])
	if hits > 1:
		await _relay("%s strikes %d times!" % [skill.name, hits])
	for _h in range(hits):
		for ti in target_indices:
			var tgt: BattleActor = _party[int(ti)]
			if not tgt.alive: continue
			var base_dmg: int = skill.damage + int(enemy.base_damage() * 0.25)
			var dealt: int = tgt.take_damage(base_dmg)
			if not tgt.alive:
				await _relay("%s takes %d damage and falls!" % [tgt.name(), dealt])
				if tgt.sprite and is_instance_valid(tgt.sprite):
					tgt.sprite.visible = false
			else:
				await _relay("%s takes %d damage." % [tgt.name(), dealt])


func _first_living_enemy() -> BattleActor:
	for e in _enemies:
		if e.alive: return e
	return null


func _on_enemy_defeated(enemy: BattleActor) -> void:
	var xp_gain: int = GameManager.scaled_xp_for_kill(
		enemy.enemy_res.exp_reward,
		GameManager.current_act,
		GameManager.act_progress
	)
	_pending_exp += xp_gain
	if enemy.sprite and is_instance_valid(enemy.sprite):
		enemy.sprite.visible = false


# =============================================================================
# BATTLE END
# =============================================================================

func _check_battle_end() -> bool:
	var any_enemy_alive: bool = false
	for e in _enemies:
		if e.alive:
			any_enemy_alive = true
			break
	var any_party_alive: bool = false
	for p in _party:
		if p.alive:
			any_party_alive = true
			break

	if not any_party_alive:
		call_deferred("_on_defeat")
		return true
	if not any_enemy_alive:
		call_deferred("_on_victory")
		return true
	return false


func _on_victory() -> void:
	_ui_locked = true
	await _relay("Victory!")
	if _pending_exp > 0:
		await _relay("Each surviving member gains %d EXP." % _pending_exp)
		for p in _party:
			if not p.alive:
				continue
			var old_level: int = p.char_res.level
			p.char_res.total_exp += _pending_exp
			var new_level: int = _maybe_levelup(p.char_res)
			if new_level > old_level:
				p.max_hp = p.char_res.max_health_at_level()
				p.level = new_level
				if new_level - old_level == 1:
					await _relay("%s reached Level %d!" % [p.char_res.name, new_level])
				else:
					await _relay("%s reached Level %d! (+%d levels)" % [
						p.char_res.name, new_level, new_level - old_level])
	GameManager.restore_party_full_hp()
	for i in range(_party.size()):
		GameManager.party_current_hp[i] = _party[i].char_res.max_health_at_level()

	var was_boss: bool = GameManager.is_boss_fight
	GameManager.on_battle_won()
	if was_boss:
		if GameManager.current_act >= 3:
			await _relay("You cleared the final act! Thanks for playing.")
			get_tree().change_scene_to_file("res://src/main_menu.tscn")
			return
		GameManager.advance_act()
	get_tree().change_scene_to_file("res://src/overworld_map.tscn")


func _on_defeat() -> void:
	_ui_locked = true
	await _relay("Your party has fallen…")
	await _relay("Game Over.")
	get_tree().change_scene_to_file("res://src/main_menu.tscn")


func _maybe_levelup(ch: Character) -> int:
	var new_level: int = GameManager.level_from_xp(ch.total_exp)
	if new_level > ch.level:
		ch.level = new_level
	return ch.level


# =============================================================================
# TEXT RELAY
# =============================================================================

func _show_turn_banner() -> void:
	_textbox.show()
	_textbox_label.text = "Turn %d" % _turn_number
	# Auto-dismiss after a short delay
	await get_tree().create_timer(0.6).timeout
	_textbox.hide()


func _relay(msg: String) -> void:
	_textbox.show()
	_textbox_label.text = msg
	# Auto-advance after a short delay
	await get_tree().create_timer(0.7).timeout
	_textbox.hide()
	await get_tree().create_timer(0.08).timeout
