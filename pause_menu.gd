extends CanvasLayer

const SETTING_SCENE = preload("res://setting_menu.tscn")

@onready var resume_button: Button = find_child("ResumeButton", true, false)
@onready var setting_button: Button = find_child("SettingButton", true, false)
@onready var retry_button: Button = find_child("RetryButton", true, false)
@onready var main_menu_button: Button = find_child("MainMenuButton", true, false)

var current_setting: Node = null

func _ready() -> void:
	hide() # Luôn ẩn khi mới vào game
	
	resume_button.pressed.connect(close_pause)
	setting_button.pressed.connect(_on_setting_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)

# Lắng nghe phím Esc 
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(current_setting):
			current_setting.queue_free()
			current_setting = null
			return
		if visible:
			close_pause()
		elif can_open_pause():
			open_pause()

func can_open_pause() -> bool:
	var scene = get_tree().current_scene
	if scene == null:
		return false
	# Không cho Pause đè lên Tutorial, GameOver hoặc Victory
	if scene.find_child("Tutorial", true, false) != null:
		return false
	var game_over = scene.find_child("GameOver", true, false)
	if game_over != null and game_over.visible:
		return false
	var victory = scene.find_child("Victory", true, false)
	if victory != null and victory.visible:
		return false
	return true

func open_pause() -> void:
	if not can_open_pause():
		return
	# Xóa nét vẽ dang dở trên màn hình nếu có 
	var scene = get_tree().current_scene
	if scene != null and scene.has_method("clear_drawing"):
		scene.clear_drawing()
		
	show()
	get_tree().paused = true

func close_pause() -> void:
	hide()
	get_tree().paused = false

func _on_setting_pressed() -> void:
	if not is_instance_valid(current_setting):
		current_setting = SETTING_SCENE.instantiate()
		add_child(current_setting)

func _on_retry_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main_menu.tscn")
