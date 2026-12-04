extends Control
 
const ACTIVE_SCENARIO : int = 4
 

const EVENT_PANEL_H := 0.60
const DESC_W_RATIO  := 0.55
const IMG_W_RATIO   := 0.38
 
const SCENARIOS : Dictionary = {
	2: {
		"title": "A Stranger",
		"desc":
			"EVENT DESC",
		"choices": [
			"Add to party",
			"Leave",
		],
	},
	3: {
		"title": "Cursed Relic",
		"desc":
			"EVENT DESC",
		"choices": [
			"Take Relic",
			"Destroy Relic",
			"Leave",
		],
	},
	4: {
		"title": "The Wandering Merchant",
		"desc":
			"EVENT DESC",
		"choices": [
			"Browse wares",
			"Attack",
			"Ask",
			"Leave",
		],
	},
}

const C_BG         := Color(0.618, 0.366, 0.1, 1.0)
const C_PANEL      := Color(0.294, 0.185, 0.064, 1.0)
const C_CARD       := Color(0.261, 0.149, 0.07, 1.0)
const C_CHOICE     := Color(0.324, 0.224, 0.058, 1.0)
const C_CHOICE_HOV := Color(0.222, 0.136, 0.041, 1.0)
const C_RULE       := Color(0.723, 0.518, 0.24, 0.8)
const C_TEXT_MAIN  := Color(0.95, 0.90, 1.00)
const C_TEXT_DIM   := Color(0.75, 0.72, 0.80)
const C_TEXT_TITLE := Color(1.00, 0.95, 1.00)
const C_IMG_PH     := Color(0.21, 0.107, 0.035, 1.0)
 
func _ready() -> void:
	_build_ui()
 
 
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		for child in get_children():
			child.queue_free()
		_build_ui()
 

func _build_ui() -> void:
	var vp  := get_viewport_rect().size
	var pad := 16.0 * (vp.x / 1280.0)
 
	var key      := ACTIVE_SCENARIO if SCENARIOS.has(ACTIVE_SCENARIO) else 4
	var scenario : Dictionary = SCENARIOS[key]
 
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
 
	var panel_h  := vp.y * EVENT_PANEL_H
	var choice_h := vp.y - panel_h
 
	_build_event_panel(vp, panel_h, pad, scenario)
	_build_choices(vp, panel_h, choice_h, pad, scenario["choices"])
 

func _build_event_panel(vp: Vector2, panel_h: float, pad: float, scenario: Dictionary) -> void:
	var panel := ColorRect.new()
	panel.color = C_PANEL
	panel.position = Vector2.ZERO
	panel.size = Vector2(vp.x, panel_h)
	add_child(panel)
 
	var rule := ColorRect.new()
	rule.color = C_RULE
	rule.position = Vector2(0, panel_h - 2)
	rule.size = Vector2(vp.x, 2)
	add_child(rule)
 
	# Title bar
	var title_h  := panel_h * 0.18
	var title_bg := ColorRect.new()
	title_bg.color = C_CARD
	title_bg.position = Vector2.ZERO
	title_bg.size = Vector2(vp.x, title_h)
	add_child(title_bg)
 
	var title_rule := ColorRect.new()
	title_rule.color = C_RULE
	title_rule.position = Vector2(0, title_h - 2)
	title_rule.size = Vector2(vp.x, 2)
	add_child(title_rule)
 
	var title_lbl := Label.new()
	title_lbl.text = scenario["title"]
	title_lbl.add_theme_font_size_override("font_size", int(title_h * 0.45))
	title_lbl.add_theme_color_override("font_color", C_TEXT_TITLE)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	title_lbl.position = Vector2(pad, 0)
	title_lbl.size = Vector2(vp.x - pad * 2, title_h)
	add_child(title_lbl)
 
	# Body — description + image placeholder
	var body_y := title_h + pad
	var body_h := panel_h - title_h - pad * 2
	var desc_w := vp.x * DESC_W_RATIO
	var img_w  := vp.x * IMG_W_RATIO
	var img_x  := desc_w + (vp.x - desc_w - img_w) * 0.5
 
	var desc := Label.new()
	desc.text = scenario["desc"]
	desc.add_theme_font_size_override("font_size", int(body_h * 0.095))
	desc.add_theme_color_override("font_color", C_TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc.position = Vector2(pad * 2, body_y)
	desc.size = Vector2(desc_w - pad * 3, body_h)
	add_child(desc)
 
	var img_size := minf(img_w, body_h) * 0.90
	var img_rect := ColorRect.new()
	img_rect.color = C_IMG_PH
	img_rect.position = Vector2(img_x, body_y + (body_h - img_size) * 0.5)
	img_rect.size = Vector2(img_size, img_size)
	add_child(img_rect)
 
	var img_lbl := Label.new()
	img_lbl.text = "EVENT\nIMAGE"
	img_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	img_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	img_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	img_lbl.position = img_rect.position
	img_lbl.size = img_rect.size
	add_child(img_lbl)
 

func _build_choices(vp: Vector2, start_y: float, total_h: float, pad: float, choices: Array) -> void:
	var count     := choices.size()
	var slot_h    := total_h / float(count)
	var inner_h   := slot_h - pad
	var font_size := int(inner_h * 0.28)
 
	for i in range(count):
		var cy := start_y + i * slot_h + pad * 0.5
		var choice_text: String = String(choices[i])
		var is_leave: bool = choice_text.to_lower().strip_edges() == "leave"

		var card := ColorRect.new()
		card.color = C_CHOICE if is_leave else C_CARD
		card.position = Vector2(pad, cy)
		card.size = Vector2(vp.x - pad * 2, inner_h)
		add_child(card)
 
		var accent := ColorRect.new()
		accent.color = C_RULE if is_leave else Color(0.35, 0.28, 0.12, 0.8)
		accent.position = Vector2(pad, cy)
		accent.size = Vector2(4, inner_h)
		add_child(accent)
 
		var lbl := Label.new()
		var display_text: String = choice_text
		if not is_leave:
			display_text += "  (not yet available)"
		lbl.text = display_text
		lbl.add_theme_font_size_override("font_size", font_size)
		lbl.add_theme_color_override("font_color", C_TEXT_MAIN if is_leave else C_TEXT_DIM)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.position = Vector2(pad + 18, cy)
		lbl.size = Vector2(vp.x - pad * 3 - 18, inner_h)
		add_child(lbl)
 
		var btn := Button.new()
		btn.flat = true
		btn.position = Vector2(pad, cy)
		btn.size = Vector2(vp.x - pad * 2, inner_h)
		btn.disabled = not is_leave
		if is_leave:
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.mouse_entered.connect(_on_choice_hover.bind(card, true))
			btn.mouse_exited.connect(_on_choice_hover.bind(card, false))
			btn.pressed.connect(_on_leave_pressed)
		add_child(btn)
 
 
func _on_choice_hover(card: ColorRect, hovering: bool) -> void:
	card.color = C_CHOICE_HOV if hovering else C_CHOICE
 
 
func _on_leave_pressed() -> void:
	GameManager.on_node_cleared()
	get_tree().change_scene_to_file("res://src/overworld_map.tscn")
