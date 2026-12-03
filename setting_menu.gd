extends CanvasLayer

@onready var music_slider: HSlider = find_child("MusicSlider", true, false)
@onready var sfx_slider: HSlider = find_child("SFXSlider", true, false)
@onready var fullscreen_check: CheckBox = find_child("FullscreenCheck", true, false)
@onready var back_button: Button = find_child("BackButton", true, false)

var music_bus_index: int
var sfx_bus_index: int

func _ready() -> void:
	music_bus_index = AudioServer.get_bus_index("Music")
	sfx_bus_index = AudioServer.get_bus_index("SFX")
	
	sync_ui()
	
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(_on_back_pressed)

func sync_ui() -> void:
	if music_bus_index != -1:
		if AudioServer.is_bus_mute(music_bus_index):
			music_slider.value = 0.0
		else:
			music_slider.value = clamp(db_to_linear(AudioServer.get_bus_volume_db(music_bus_index)), 0.0, 1.0)
			
	if sfx_bus_index != -1:
		if AudioServer.is_bus_mute(sfx_bus_index):
			sfx_slider.value = 0.0
		else:
			sfx_slider.value = clamp(db_to_linear(AudioServer.get_bus_volume_db(sfx_bus_index)), 0.0, 1.0)
			
	var mode = DisplayServer.window_get_mode()
	fullscreen_check.button_pressed = (mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

func _on_music_changed(value: float) -> void:
	if music_bus_index == -1: return
	AudioServer.set_bus_volume_db(music_bus_index, linear_to_db(value))
	AudioServer.set_bus_mute(music_bus_index, value <= 0.001)

func _on_sfx_changed(value: float) -> void:
	if sfx_bus_index == -1: return
	AudioServer.set_bus_volume_db(sfx_bus_index, linear_to_db(value))
	AudioServer.set_bus_mute(sfx_bus_index, value <= 0.001)

func _on_fullscreen_toggled(toggled_on: bool) -> void:
	if toggled_on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_back_pressed() -> void:
	queue_free() 	
