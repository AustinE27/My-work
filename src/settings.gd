extends Control

## Settings screen.
## - Resolution dropdown (480p .. 4K presets)
## - Volume slider (non-functional, visual only for now)
## - Difficulty slider (non-functional, visual only for now)
## - Back button returns to the main menu

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(854,  480),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]
const RESOLUTION_LABELS: Array[String] = [
	"854 x 480 (480p)",
	"1280 x 720 (720p)",
	"1600 x 900 (900p)",
	"1920 x 1080 (1080p)",
	"2560 x 1440 (1440p)",
	"3840 x 2160 (4K)",
]

@onready var _resolution_option: OptionButton = $Center/VBox/ResolutionRow/ResolutionOption
@onready var _volume_slider: HSlider = $Center/VBox/VolumeRow/VolumeSlider
@onready var _difficulty_slider: HSlider = $Center/VBox/DifficultyRow/DifficultySlider
@onready var _volume_value: Label = $Center/VBox/VolumeRow/VolumeValue
@onready var _difficulty_value: Label = $Center/VBox/DifficultyRow/DifficultyValue
@onready var _back_button: Button = $Center/VBox/BackButton


func _ready() -> void:
	# Populate resolution dropdown
	_resolution_option.clear()
	for i in range(RESOLUTION_LABELS.size()):
		_resolution_option.add_item(RESOLUTION_LABELS[i], i)

	# Reflect current window size
	var current: Vector2i = DisplayServer.window_get_size()
	var best_idx: int = 1  # default to 720p
	for i in range(RESOLUTIONS.size()):
		if RESOLUTIONS[i] == current:
			best_idx = i
			break
	_resolution_option.select(best_idx)
	_resolution_option.item_selected.connect(_on_resolution_selected)

	_volume_slider.value_changed.connect(_on_volume_changed)
	_difficulty_slider.value_changed.connect(_on_difficulty_changed)
	_back_button.pressed.connect(_on_back_pressed)

	_on_volume_changed(_volume_slider.value)
	_on_difficulty_changed(_difficulty_slider.value)


func _on_resolution_selected(idx: int) -> void:
	if idx < 0 or idx >= RESOLUTIONS.size():
		return
	var res: Vector2i = RESOLUTIONS[idx]
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(res)


func _on_volume_changed(v: float) -> void:
	_volume_value.text = "%d%%" % int(v)
	# Non-functional


func _on_difficulty_changed(v: float) -> void:
	var labels := ["Easy", "Normal", "Hard", "Nightmare"]
	var idx: int = clampi(int(v), 0, labels.size() - 1)
	_difficulty_value.text = labels[idx]
	# Non-functional


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://src/main_menu.tscn")
