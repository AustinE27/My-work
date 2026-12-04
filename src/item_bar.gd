extends CanvasLayer

## Persistent 5-slot item bar, anchored to the top-right of the viewport.

const SLOT_SIZE: Vector2 = Vector2(36, 36)
const SLOT_GAP: float = 4.0
const MARGIN: Vector2 = Vector2(8, 8)


func _ready() -> void:
	layer = 10
	_build()


func _build() -> void:
	var max_slots: int = GameManager.MAX_ITEMS if "MAX_ITEMS" in GameManager else 5
	var total_w: float = SLOT_SIZE.x * max_slots + SLOT_GAP * (max_slots - 1)
	var vp_w: float = get_viewport().get_visible_rect().size.x

	var root := Control.new()
	root.name = "Root"
	root.position = Vector2(vp_w - total_w - MARGIN.x, MARGIN.y)
	root.size = Vector2(total_w, SLOT_SIZE.y)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Backdrop
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.35)
	bg.position = Vector2(-4, -4)
	bg.size = Vector2(total_w + 8, SLOT_SIZE.y + 8)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	for i in range(max_slots):
		var slot := Button.new()
		slot.disabled = true
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.position = Vector2(i * (SLOT_SIZE.x + SLOT_GAP), 0)
		slot.size = SLOT_SIZE
		slot.text = ""
		slot.add_theme_color_override("font_color_disabled", Color(0.75, 0.7, 0.6, 1))
		slot.add_theme_font_size_override("font_size", 10)

		if i < GameManager.items.size():
			var item: Dictionary = GameManager.items[i]
			slot.text = str(item.get("abbrev", item.get("name", "?")))
		root.add_child(slot)
