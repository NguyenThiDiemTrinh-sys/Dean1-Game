extends Control

const SETTING_SCENE = preload("res://setting_menu.tscn")
const ARTWORK_SIZE := Vector2(1152.0, 648.0)

@onready var artwork: Control = $Artwork

@onready var parallax_layers := {
	$Artwork/Monsters: 4.0,
	$Artwork/Eyes: 4.0,
	$Artwork/Beam: 7.0,
	$Artwork/Player: 9.0,
	$Artwork/Cloth: 11.0,
	$Artwork/Smoke: 14.0,
}

var parallax_offset := Vector2.ZERO

func _ready() -> void:
	AudioManager.play_menu()
	resized.connect(_fit_artwork)
	_fit_artwork()

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://game.tscn")


func _on_setting_pressed() -> void:
	var setting_menu = SETTING_SCENE.instantiate()
	add_child(setting_menu)
	
func _process(delta: float) -> void:
	var mouse := get_local_mouse_position() / size * 2.0 - Vector2.ONE
	var target := -mouse.clamp(-Vector2.ONE, Vector2.ONE)
	parallax_offset = parallax_offset.lerp(target, 1.0 - exp(-8.0 * delta))

	for layer in parallax_layers:
		layer.position = parallax_offset * parallax_layers[layer]
		
func _fit_artwork() -> void:
	var fit := maxf(size.x / ARTWORK_SIZE.x, size.y / ARTWORK_SIZE.y)
	artwork.position = (size - ARTWORK_SIZE) * 0.5
	artwork.scale = Vector2.ONE * fit * 1.05
