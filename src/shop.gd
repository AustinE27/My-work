extends Control
 
const LEFT_PANEL_W   := 0.60   # left panel takes 60 % of screen width
const GRID_BOTTOM_H  := 0.75   # grid section starts at 75 % from the top
const PADDING        := 16.0   # general padding in pixels (scaled below)
 
# Placeholder data
const ITEM_COUNT := 6
const ITEMS := [
	{ "name": "Firebomb (I)",      "price": 15, "desc": "A basic firebomb, deals low damage based on level to an enemy." },
	{ "name": "Health Potion (I)",   "price": 50,  "desc": "Restores 40% of a party members HP." },
	{ "name": "Firebomb (II)",  "price": 35, "desc": "An intermediate firebomb, deals damage based on level to an enemy." },
	{ "name": "Necronomicon (III)",     "price": 300, "desc": "Once per combat, restore the first party memeber that falls to 1 HP." },
	{ "name": "Knive Gloves (II)",          "price": 120, "desc": "Increases party member damage by 5%, Freddy gains 10% more." },
	{ "name": "Djinn's Lamp (III)",     "price": 200, "desc": "A the start of combat, deal low damage based on highest level to all enemies." },
]
 
var _detail_thumbnail : ColorRect
var _detail_name      : Label
var _detail_price     : Label
var _detail_desc      : Label
var _item_buttons     : Array[Button] = []
var _selected_index   : int = 0
 
func _ready() -> void:
	_build_ui()
	_select_item(0)
 
 
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		for child in get_children():
			child.queue_free()
		_item_buttons.clear()
		_build_ui()
		_select_item(_selected_index)
 
 
# UI construction
func _build_ui() -> void:
	var vp   := get_viewport_rect().size
	var pad  := PADDING * (vp.x / 1280.0)
 
	var left_w   := vp.x * LEFT_PANEL_W
	var right_w  := vp.x - left_w
	var grid_y   := vp.y * (1.0 - GRID_BOTTOM_H)
	var header_h := grid_y
	var grid_h   := vp.y - grid_y
 
	# ── Background ──────────────────────────────────────────────────────────
	var bg := ColorRect.new()
	bg.color = Color(0.618, 0.366, 0.1, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
 
	# ── Left panel ──────────────────────────────────────────────────────────
	_build_header(left_w, header_h)
	_build_grid(left_w, grid_y, grid_h, pad)
 
	# ── Right panel ─────────────────────────────────────────────────────────
	_build_detail(left_w, right_w, vp.y, pad)
 
	# ── Vertical divider ────────────────────────────────────────────────────
	var divider := ColorRect.new()
	divider.color = Color(0.556, 0.307, 0.12, 0.6)
	divider.position = Vector2(left_w, 0)
	divider.size = Vector2(2, vp.y)
	add_child(divider)
 
 
func _build_header(left_w: float, header_h: float) -> void:
	# Background for the header
	var hdr_bg := ColorRect.new()
	hdr_bg.color = Color(0.618, 0.366, 0.1, 1.0)
	hdr_bg.position = Vector2.ZERO
	hdr_bg.size = Vector2(left_w, header_h)
	add_child(hdr_bg)
 
	var rule := ColorRect.new()
	rule.color = Color(0.474, 0.198, 0.053, 0.8)
	rule.position = Vector2(0, header_h - 2)
	rule.size = Vector2(left_w, 2)
	add_child(rule)
 
	# "SHOP" label
	var lbl := Label.new()
	lbl.text = "SHOP"
	lbl.add_theme_font_size_override("font_size", int(header_h * 0.45))
	lbl.add_theme_color_override("font_color", Color(0.999, 0.876, 0.638, 1.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, 0)
	lbl.size = Vector2(left_w, header_h)
	add_child(lbl)
 
 
func _build_grid(left_w: float, grid_y: float, grid_h: float, pad: float) -> void:
	# Grid background
	var grid_bg := ColorRect.new()
	grid_bg.color = Color(0.168, 0.083, 0.024, 1.0)
	grid_bg.position = Vector2(0, grid_y)
	grid_bg.size = Vector2(left_w, grid_h)
	add_child(grid_bg)
 

	const COLS := 2
	const ROWS := 3
	var cell_w := (left_w - pad * (COLS + 1)) / COLS
	var cell_h := (grid_h - pad * (ROWS + 1)) / ROWS
 
	for i in range(ITEM_COUNT):
		var col := i % COLS
		var row := i / COLS
		var cx  := pad + col * (cell_w + pad)
		var cy  := grid_y + pad + row * (cell_h + pad)
		_build_item_card(i, cx, cy, cell_w, cell_h, pad)
 
 
func _build_item_card(index: int, x: float, y: float, w: float, h: float, pad: float) -> void:
	# Card background
	var card_bg := ColorRect.new()
	card_bg.color = Color(0.618, 0.366, 0.1, 1.0)
	card_bg.position = Vector2(x, y)
	card_bg.size = Vector2(w, h)
	add_child(card_bg)
 
	# Thumbnail placeholder
	var thumb := ColorRect.new()
	var thumb_size := h * 0.55
	thumb.color = Color(0.36, 0.254, 0.192, 1.0)
	thumb.position = Vector2(x + (w - thumb_size) * 0.5, y + pad * 0.5)
	thumb.size = Vector2(thumb_size, thumb_size)
	add_child(thumb)
 
	var thumb_lbl := Label.new()
	thumb_lbl.text = "IMG"
	thumb_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	thumb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thumb_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	thumb_lbl.position = thumb.position
	thumb_lbl.size = thumb.size
	add_child(thumb_lbl)
 
	# Price label
	var price_lbl := Label.new()
	price_lbl.text = "%d G" % ITEMS[index]["price"]
	price_lbl.add_theme_font_size_override("font_size", int(h * 0.14))
	price_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_lbl.position = Vector2(x, y + thumb_size + pad * 0.5)
	price_lbl.size = Vector2(w, h - thumb_size - pad * 0.5)
	add_child(price_lbl)
 
	# Invisible button over the whole card for selection
	var btn := Button.new()
	btn.flat = true
	btn.position = Vector2(x, y)
	btn.size = Vector2(w, h)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("item_index", index)
	btn.pressed.connect(_on_item_pressed.bind(index))
	add_child(btn)
	_item_buttons.append(btn)
 
 
func _build_detail(left_x: float, right_w: float, vp_h: float, pad: float) -> void:
	var det_bg := ColorRect.new()
	det_bg.color = Color(0.327, 0.184, 0.032, 1.0)
	det_bg.position = Vector2(left_x, 0)
	det_bg.size = Vector2(right_w, vp_h)
	add_child(det_bg)
 
	var inner_x := left_x + pad * 2
	var inner_w := right_w - pad * 4
	var cur_y   := pad * 2
 
	var img_size := minf(inner_w, vp_h * 0.35)
	_detail_thumbnail = ColorRect.new()
	_detail_thumbnail.color = Color(0.36, 0.254, 0.192, 1.0)
	_detail_thumbnail.position = Vector2(left_x + (right_w - img_size) * 0.5, cur_y)
	_detail_thumbnail.size = Vector2(img_size, img_size)
	add_child(_detail_thumbnail)
 
	var img_lbl := Label.new()
	img_lbl.text = "ITEM IMAGE"
	img_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	img_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	img_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	img_lbl.position = _detail_thumbnail.position
	img_lbl.size = _detail_thumbnail.size
	add_child(img_lbl)
 
	cur_y += img_size + pad * 1.5
 
	# Item name
	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", int(vp_h * 0.035))
	_detail_name.add_theme_color_override("font_color", Color(0.95, 0.90, 1.0))
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.position = Vector2(inner_x, cur_y)
	_detail_name.size = Vector2(inner_w, vp_h * 0.06)
	add_child(_detail_name)
 
	cur_y += vp_h * 0.06 + pad
 
	# Item price
	_detail_price = Label.new()
	_detail_price.add_theme_font_size_override("font_size", int(vp_h * 0.028))
	_detail_price.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_detail_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_price.position = Vector2(inner_x, cur_y)
	_detail_price.size = Vector2(inner_w, vp_h * 0.05)
	add_child(_detail_price)
 
	cur_y += vp_h * 0.05 + pad * 1.5
 
	# Divider line
	var sep := ColorRect.new()
	sep.color = Color(0.4, 0.35, 0.5, 0.5)
	sep.position = Vector2(inner_x, cur_y)
	sep.size = Vector2(inner_w, 2)
	add_child(sep)
 
	cur_y += pad * 1.5
 
	# Description (leave some space at the bottom for the action buttons)
	_detail_desc = Label.new()
	_detail_desc.add_theme_font_size_override("font_size", int(vp_h * 0.022))
	_detail_desc.add_theme_color_override("font_color", Color(0.75, 0.72, 0.80))
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.position = Vector2(inner_x, cur_y)
	var btn_area_h: float = vp_h * 0.14
	_detail_desc.size = Vector2(inner_w, max(0.0, vp_h - cur_y - pad * 2 - btn_area_h))
	add_child(_detail_desc)

	# ── Action buttons (Buy — disabled for now, Exit Shop) ──────────────────
	var buttons_y: float = vp_h - btn_area_h - pad
	var btn_h: float = vp_h * 0.09
	var btn_w: float = (inner_w - pad) * 0.5

	var buy_btn := Button.new()
	buy_btn.text = "Buy (disabled)"
	buy_btn.disabled = true
	buy_btn.position = Vector2(inner_x, buttons_y)
	buy_btn.size = Vector2(btn_w, btn_h)
	add_child(buy_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Shop"
	exit_btn.position = Vector2(inner_x + btn_w + pad, buttons_y)
	exit_btn.size = Vector2(btn_w, btn_h)
	exit_btn.pressed.connect(_on_exit_pressed)
	add_child(exit_btn)


func _on_exit_pressed() -> void:
	# Record the node visit and return to the overworld.
	GameManager.on_node_cleared()
	get_tree().change_scene_to_file("res://src/overworld_map.tscn")
 

# Selection logic
func _on_item_pressed(index: int) -> void:
	_select_item(index)
 
 
func _select_item(index: int) -> void:
	_selected_index = index
	var item : Dictionary = ITEMS[index]
	_detail_name.text  = item["name"]
	_detail_price.text = "%d Gold" % item["price"]
	_detail_desc.text  = item["desc"]
