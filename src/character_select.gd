extends Control


const CHARACTERS_DIR: String = "res://src/character_stats/friendly/"
const SPRITES_DIR: String    = "res://sprites/Characters/"

const LEFT_PANEL_W  := 0.60
const GRID_BOTTOM_H := 0.78
const PADDING       := 16.0
const COLS          := 2

const PARTY_MIN := 1
const PARTY_MAX := 3

const C_BG          := Color(0.618, 0.366, 0.1, 1.0)
const C_PANEL       := Color(0.294, 0.185, 0.064, 1.0)
const C_CARD        := Color(0.261, 0.149, 0.07, 1.0)
const C_CARD_SEL    := Color(0.324, 0.224, 0.058, 1.0)
const C_CARD_HOV    := Color(0.222, 0.136, 0.041, 1.0)
const C_RULE        := Color(0.723, 0.518, 0.24, 0.8)
const C_ACCENT      := Color(0.723, 0.391, 0.182, 1.0)
const C_GOLD        := Color(1.00, 0.85, 0.30)
const C_TEXT_MAIN   := Color(0.95, 0.90, 1.00)
const C_TEXT_DIM    := Color(0.75, 0.72, 0.80)
const C_TEXT_TITLE  := Color(1.00, 0.95, 1.00)
const C_IMG_PH      := Color(0.21, 0.107, 0.035, 1.0)
const C_BTN_OK      := Color(0.25, 0.45, 0.25)
const C_BTN_OK_HOV  := Color(0.35, 0.60, 0.35)
const C_BTN_DIS     := Color(0.161, 0.087, 0.019, 1.0)

# Runtime data
var _characters: Array = []      # Array[Character]
var _selected_detail: int = 0
var _party: Array[int] = []      # indices into _characters

# UI refs
var _card_bgs: Array[ColorRect] = []
var _detail_nodes: Dictionary = {}
var _proceed_card: ColorRect = null
var _proceed_lbl: Label = null
var _party_lbl: Label = null
var _pad: float = 16.0
var _detail_anim: Node2D = null


# =============================================================================
# ENTRY
# =============================================================================

func _ready() -> void:
	_load_characters()
	_build_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		for child in get_children():
			child.queue_free()
		_card_bgs.clear()
		_detail_nodes.clear()
		_party.clear()
		_selected_detail = 0
		_detail_anim = null
		_build_ui()


# =============================================================================
# CHARACTER LOADING
# =============================================================================

func _load_characters() -> void:
	_characters.clear()
	var dir := DirAccess.open(CHARACTERS_DIR)
	if dir == null:
		push_error("[character_select] Could not open %s" % CHARACTERS_DIR)
		return
	dir.list_dir_begin()
	var files: Array[String] = []
	while true:
		var fname: String = dir.get_next()
		if fname == "":
			break
		if dir.current_is_dir():
			continue
		if not fname.ends_with(".tres"):
			continue
		files.append(fname)
	dir.list_dir_end()
	files.sort()  # stable, alphabetical
	for fname in files:
		var path := CHARACTERS_DIR + fname
		var res: Resource = load(path)
		if res is Character:
			_characters.append(res)


# =============================================================================
# SPRITE HELPERS
# =============================================================================

func _make_character_sprite(char_id: String, parent: Control, cx: float, cy: float, target_px: float) -> Node2D:
	if char_id == "":
		return null
	var tex_path := SPRITES_DIR + char_id + ".png"
	if not ResourceLoader.exists(tex_path):
		return null
	var tex: Texture2D = load(tex_path)
	if tex == null:
		return null

	var tex_w: int = tex.get_width()
	var tex_h: int = tex.get_height()
	var frame_h: int = tex_h
	var frame_count: int = max(1, int(tex_w / max(1, frame_h)))
	var frame_w: int = frame_h  # frames are square

	var node: Node2D
	if frame_count > 1:
		var anim := AnimatedSprite2D.new()
		var frames := SpriteFrames.new()
		frames.add_animation("idle")
		frames.set_animation_loop("idle", true)
		frames.set_animation_speed("idle", 4.0)
		for i in range(frame_count):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * frame_w, 0, frame_w, frame_h)
			frames.add_frame("idle", atlas)
		anim.sprite_frames = frames
		anim.play("idle")
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node = anim
	else:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node = spr

	var scale: float = target_px / float(frame_h)
	node.scale = Vector2(scale, scale)
	node.position = Vector2(cx, cy)
	parent.add_child(node)
	return node


# =============================================================================
# UI CONSTRUCTION
# =============================================================================

func _build_ui() -> void:
	var vp   := get_viewport_rect().size
	_pad = PADDING * (vp.x / 1280.0)
	var pad  := _pad

	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var left_w   := vp.x * LEFT_PANEL_W
	var right_w  := vp.x - left_w
	var grid_y   := vp.y * (1.0 - GRID_BOTTOM_H)
	var header_h := grid_y

	_build_header(left_w, header_h)
	_build_scrollable_grid(left_w, grid_y, vp.y - grid_y, pad)
	_build_detail(left_w, right_w, vp.y, pad)

	# Vertical divider
	var div := ColorRect.new()
	div.color = Color(0.4, 0.35, 0.5, 0.6)
	div.position = Vector2(left_w, 0)
	div.size = Vector2(2, vp.y)
	add_child(div)

	_refresh_detail()
	_refresh_proceed()


func _build_header(left_w: float, header_h: float) -> void:
	var hdr_bg := ColorRect.new()
	hdr_bg.color = C_PANEL
	hdr_bg.size = Vector2(left_w, header_h)
	add_child(hdr_bg)

	var rule := ColorRect.new()
	rule.color = C_RULE
	rule.position = Vector2(0, header_h - 2)
	rule.size = Vector2(left_w, 2)
	add_child(rule)

	var lbl := Label.new()
	lbl.text = "Select your party"
	lbl.add_theme_font_size_override("font_size", int(header_h * 0.38))
	lbl.add_theme_color_override("font_color", C_TEXT_TITLE)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	lbl.size = Vector2(left_w, header_h)
	add_child(lbl)


func _build_scrollable_grid(left_w: float, grid_y: float, grid_h: float, pad: float) -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, grid_y)
	scroll.size = Vector2(left_w, grid_h)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode   = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)

	var count: int = max(1, _characters.size())
	var rows: int  = ceili(float(count) / COLS)
	var cell_w: float = (left_w - pad * (COLS + 1)) / COLS
	var cell_h: float = cell_w * 1.15
	var content_h: float = rows * (cell_h + pad) + pad

	var inner := Control.new()
	inner.custom_minimum_size = Vector2(left_w, content_h)
	scroll.add_child(inner)

	var grid_bg := ColorRect.new()
	grid_bg.color = Color(0.161, 0.087, 0.019, 1.0)
	grid_bg.size = Vector2(left_w, content_h)
	inner.add_child(grid_bg)

	for i in range(_characters.size()):
		var col := i % COLS
		var row := i / COLS
		var cx := pad + col * (cell_w + pad)
		var cy := pad + row * (cell_h + pad)
		_build_character_card(inner, i, cx, cy, cell_w, cell_h, pad)


func _build_character_card(parent: Control, index: int,
		x: float, y: float, w: float, h: float, pad: float) -> void:
	var card := ColorRect.new()
	card.color = C_CARD
	card.position = Vector2(x, y)
	card.size = Vector2(w, h)
	parent.add_child(card)
	_card_bgs.append(card)

	var thumb_size: float = w * 0.55
	var thumb_bg := ColorRect.new()
	thumb_bg.color = C_IMG_PH
	thumb_bg.position = Vector2(x + (w - thumb_size) * 0.5, y + pad * 0.5)
	thumb_bg.size = Vector2(thumb_size, thumb_size)
	parent.add_child(thumb_bg)

	var ch: Character = _characters[index]
	var char_id: String = ch.id
	if char_id == "":
		char_id = _id_from_name(ch.name)
	var sprite_cx: float = x + w * 0.5
	var sprite_cy: float = y + pad * 0.5 + thumb_size * 0.5
	_make_character_sprite(char_id, parent, sprite_cx, sprite_cy, thumb_size * 0.78)

	var name_lbl := Label.new()
	name_lbl.text = ch.name
	name_lbl.add_theme_font_size_override("font_size", int(h * 0.11))
	name_lbl.add_theme_color_override("font_color", C_TEXT_MAIN)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(x, y + thumb_size + pad * 0.6)
	name_lbl.size = Vector2(w, h - thumb_size - pad * 0.6)
	parent.add_child(name_lbl)

	var sel_bar := ColorRect.new()
	sel_bar.color = C_ACCENT
	sel_bar.position = Vector2(x, y + h - 5)
	sel_bar.size = Vector2(w, 5)
	sel_bar.visible = false
	parent.add_child(sel_bar)

	var btn := Button.new()
	btn.flat = true
	btn.position = Vector2(x, y)
	btn.size = Vector2(w, h)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_entered.connect(_on_card_hover.bind(index, true))
	btn.mouse_exited.connect(_on_card_hover.bind(index, false))
	btn.pressed.connect(_on_card_pressed.bind(index, card, sel_bar))
	parent.add_child(btn)


func _build_detail(left_x: float, right_w: float, vp_h: float, pad: float) -> void:
	var det_bg := ColorRect.new()
	det_bg.color = Color(0.161, 0.087, 0.019, 1.0)
	det_bg.position = Vector2(left_x, 0)
	det_bg.size = Vector2(right_w, vp_h)
	add_child(det_bg)

	var inner_x := left_x + pad * 2
	var inner_w := right_w - pad * 4
	var cur_y   := pad * 2

	var img_size := minf(inner_w, vp_h * 0.32)
	var img_rect := ColorRect.new()
	img_rect.color = C_IMG_PH
	img_rect.position = Vector2(left_x + (right_w - img_size) * 0.5, cur_y)
	img_rect.size = Vector2(img_size, img_size)
	add_child(img_rect)
	_detail_nodes["img_bg"] = img_rect
	_detail_nodes["img_rect"] = img_rect
	_detail_nodes["img_size"] = img_size

	cur_y += img_size + pad * 1.5

	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", int(vp_h * 0.033))
	name_lbl.add_theme_color_override("font_color", C_TEXT_TITLE)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(inner_x, cur_y)
	name_lbl.size = Vector2(inner_w, vp_h * 0.055)
	add_child(name_lbl)
	_detail_nodes["name"] = name_lbl
	cur_y += vp_h * 0.055

	var sep0 := ColorRect.new()
	sep0.color = C_RULE
	sep0.position = Vector2(inner_x, cur_y)
	sep0.size = Vector2(inner_w, 2)
	add_child(sep0)
	cur_y += pad * 1.2

	var stat_font := int(vp_h * 0.022)
	var stat_h    := vp_h * 0.042

	for stat in [["HP", "hp"], ["ATK", "atk"], ["DEF", "def"], ["Weakness", "weakness"]]:
		var row_bg := ColorRect.new()
		row_bg.color = C_CARD
		row_bg.position = Vector2(inner_x, cur_y)
		row_bg.size = Vector2(inner_w, stat_h)
		add_child(row_bg)

		var key_lbl := Label.new()
		key_lbl.text = stat[0]
		key_lbl.add_theme_font_size_override("font_size", stat_font)
		key_lbl.add_theme_color_override("font_color", C_GOLD)
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_lbl.position = Vector2(inner_x + pad, cur_y)
		key_lbl.size = Vector2(inner_w * 0.38, stat_h)
		add_child(key_lbl)

		var val_lbl := Label.new()
		val_lbl.add_theme_font_size_override("font_size", stat_font)
		val_lbl.add_theme_color_override("font_color", C_TEXT_MAIN)
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.position = Vector2(inner_x + inner_w * 0.40, cur_y)
		val_lbl.size = Vector2(inner_w * 0.60, stat_h)
		add_child(val_lbl)
		_detail_nodes[stat[1]] = val_lbl

		cur_y += stat_h + pad * 0.35

	cur_y += pad * 0.8

	var sep1 := ColorRect.new()
	sep1.color = C_RULE
	sep1.position = Vector2(inner_x, cur_y)
	sep1.size = Vector2(inner_w, 2)
	add_child(sep1)
	cur_y += pad * 1.2

	var party_lbl := Label.new()
	party_lbl.add_theme_font_size_override("font_size", int(vp_h * 0.022))
	party_lbl.add_theme_color_override("font_color", C_TEXT_DIM)
	party_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	party_lbl.position = Vector2(inner_x, cur_y)
	party_lbl.size = Vector2(inner_w, vp_h * 0.04)
	add_child(party_lbl)
	_party_lbl = party_lbl
	cur_y += vp_h * 0.04 + pad * 1.5

	var btn_h := vp_h * 0.07
	var proceed_card := ColorRect.new()
	proceed_card.position = Vector2(inner_x, cur_y)
	proceed_card.size = Vector2(inner_w, btn_h)
	add_child(proceed_card)
	_proceed_card = proceed_card

	var proceed_lbl := Label.new()
	proceed_lbl.text = "Proceed"
	proceed_lbl.add_theme_font_size_override("font_size", int(btn_h * 0.38))
	proceed_lbl.add_theme_color_override("font_color", C_TEXT_TITLE)
	proceed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	proceed_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	proceed_lbl.position = Vector2(inner_x, cur_y)
	proceed_lbl.size = Vector2(inner_w, btn_h)
	add_child(proceed_lbl)
	_proceed_lbl = proceed_lbl

	var proceed_btn := Button.new()
	proceed_btn.flat = true
	proceed_btn.position = Vector2(inner_x, cur_y)
	proceed_btn.size = Vector2(inner_w, btn_h)
	proceed_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	proceed_btn.mouse_entered.connect(_on_proceed_hover.bind(true))
	proceed_btn.mouse_exited.connect(_on_proceed_hover.bind(false))
	proceed_btn.pressed.connect(_on_proceed_pressed)
	add_child(proceed_btn)


# =============================================================================
# STATE REFRESH
# =============================================================================

func _refresh_detail() -> void:
	if _characters.is_empty():
		(_detail_nodes["name"] as Label).text = "No characters found"
		return
	var ch: Character = _characters[_selected_detail]
	(_detail_nodes["name"] as Label).text  = ch.name
	(_detail_nodes["hp"] as Label).text    = str(ch.max_health_at_level())
	(_detail_nodes["atk"] as Label).text   = str(ch.damage_at_level())
	(_detail_nodes["def"] as Label).text   = str(ch.defense_at_level())
	(_detail_nodes["weakness"] as Label).text = ch.weakness

	# Refresh detail portrait sprite
	if _detail_anim and is_instance_valid(_detail_anim):
		_detail_anim.queue_free()
		_detail_anim = null

	var img_rect: ColorRect = _detail_nodes["img_rect"]
	var img_size: float = _detail_nodes["img_size"]
	var cx: float = img_rect.position.x + img_size * 0.5
	var cy: float = img_rect.position.y + img_size * 0.5
	var char_id: String = ch.id
	if char_id == "":
		char_id = _id_from_name(ch.name)
	var spr := _make_character_sprite(char_id, self, cx, cy, img_size * 0.78)
	# Track whichever sprite we made so we can free it next refresh
	_detail_anim = spr


func _refresh_party_label() -> void:
	if _party_lbl == null:
		return
	_party_lbl.text = "Party: %d / %d selected  (min %d)" % [_party.size(), PARTY_MAX, PARTY_MIN]


func _refresh_proceed() -> void:
	_refresh_party_label()
	if _proceed_card == null:
		return
	var can_proceed := _party.size() >= PARTY_MIN
	_proceed_card.color = C_BTN_OK if can_proceed else C_BTN_DIS


func _refresh_card_colours() -> void:
	for i in range(_card_bgs.size()):
		_card_bgs[i].color = C_CARD_SEL if i in _party else C_CARD


# =============================================================================
# INTERACTION
# =============================================================================

func _on_card_hover(index: int, hovering: bool) -> void:
	if index in _party:
		return
	_card_bgs[index].color = C_CARD_HOV if hovering else C_CARD


func _on_card_pressed(index: int, _card: ColorRect, sel_bar: ColorRect) -> void:
	_selected_detail = index
	_refresh_detail()

	if index in _party:
		_party.erase(index)
		sel_bar.visible = false
	else:
		if _party.size() < PARTY_MAX:
			_party.append(index)
			sel_bar.visible = true

	_refresh_card_colours()
	_refresh_proceed()


func _on_proceed_hover(hovering: bool) -> void:
	if _party.size() < PARTY_MIN:
		return
	_proceed_card.color = C_BTN_OK_HOV if hovering else C_BTN_OK


func _on_proceed_pressed() -> void:
	if _party.size() < PARTY_MIN:
		return
	var chosen: Array = []
	for idx in _party:
		chosen.append(_characters[idx])
	GameManager.set_initial_party(chosen)
	get_tree().change_scene_to_file("res://src/overworld_map.tscn")


# =============================================================================
# UTIL
# =============================================================================

func _id_from_name(n: String) -> String:
	# Fallback to derive an id from a display name
	var parts: PackedStringArray = n.split(" ")
	var out := ""
	for p in parts:
		if p.length() > 0:
			out += p[0].to_upper()
	return out
