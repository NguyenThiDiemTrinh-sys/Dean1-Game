extends Control

const SETTING_SCENE = preload("res://setting_menu.tscn")

func _ready() -> void:
	AudioManager.play_menu()

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://game.tscn")


func _on_setting_pressed() -> void:
	var setting_menu = SETTING_SCENE.instantiate()
	add_child(setting_menu)
