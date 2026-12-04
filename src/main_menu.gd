extends Control

func _ready() -> void:
	$CenterContainer/VBoxContainer/Play.pressed.connect(_on_play_pressed)
	$CenterContainer/VBoxContainer/Options.pressed.connect(_on_options_pressed)
	$CenterContainer/VBoxContainer/Exit.pressed.connect(_on_exit_pressed)


func _on_play_pressed() -> void:
	GameManager.start_new_game()
	get_tree().change_scene_to_file("res://src/character_select.tscn")


func _on_options_pressed() -> void:
	get_tree().change_scene_to_file("res://src/settings.tscn")


func _on_exit_pressed() -> void:
	get_tree().quit()
