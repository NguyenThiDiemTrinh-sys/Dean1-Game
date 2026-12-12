extends Node2D

const SUMMONING_MOTE_TEXTURE = preload("res://smoke_explosion/circle_32.png")
const SUMMONING_SMOKE_SCENE = preload("res://smoke_explosion/smoke_explosion.tscn")

var normal_mob_scene = preload("res://characters/mob.tscn")
var ranged_mob_scene = preload("res://characters/ranged_mob.tscn") 
var bomber_mob_scene = preload("res://characters/bomber_mob.tscn")
var boss_scene = preload("res://characters/boss.tscn")
#item
var item_heart_scene = preload("res://item/item_heart.tscn")
var item_shield_scene = preload("res://item/item_shield.tscn")
var item_book_scene = preload("res://item/item_book.tscn")

@onready var health_icons = $UI/HealthIcons
@onready var game_over_screen = $GameOver
@onready var victory_screen = $Victory
@onready var spawn_timer = $SpawnTimer
@onready var player = $Player
@onready var draw_line = $UI/DrawLine
@onready var dungeon_map= $DungeonMap
@onready var boss_timer = $BossTimer
@onready var boss_progress_bar = $UI/BossProgressBar
@onready var book_spawn_point = $BookSpawnPoint
@onready var boss_spawn_point = $BossSpawnPoint

var is_drawing = false
var stroke_points = [] #mảng lưu trữ toạ độ của nét vẽ
var kill_count = 0 #đếm số quái chết để spawn item
var is_boss_fight = false # Dùng để tắt rớt item khi đang đánh Boss
@onready var book_arrow: Sprite2D = $UI/BookArrow
var tracked_book: Node2D

func _ready():
	book_arrow.hide()
	AudioManager.play_gameplay()
	player.health_changed.connect(_on_player_health_changed)
	player.player_died.connect(_on_player_died)
	# thanh đếm thời gian
	boss_progress_bar.max_value = boss_timer.wait_time
	boss_progress_bar.step = 0.01
	boss_progress_bar.value = 0.0
	_on_player_health_changed(player.health)
	
func _process(delta):
	if not is_boss_fight and not boss_timer.is_stopped():
		boss_progress_bar.value = boss_timer.wait_time - boss_timer.time_left
	_update_book_arrow()

func _update_book_arrow() -> void:
	if not is_instance_valid(tracked_book):
		book_arrow.hide()
		return

	var screen_rect := get_viewport().get_visible_rect()
	var book_on_screen := tracked_book.get_global_transform_with_canvas().origin

	if screen_rect.has_point(book_on_screen):
		book_arrow.hide()
		return

	var center := screen_rect.get_center()
	var offset := book_on_screen - center
	var vertical_margin := 136.0 if offset.y < 0.0 else 60.0
	var half_size := (screen_rect.size * 0.5 - Vector2(60.0, vertical_margin)).max(Vector2.ONE)
	var edge_scale := maxf(
		absf(offset.x) / half_size.x,
		absf(offset.y) / half_size.y
	)

	book_arrow.position = center + offset / edge_scale
	book_arrow.rotation = offset.angle() + PI
	book_arrow.show()
	
func _on_player_health_changed(new_health):
	for i in range(health_icons.get_child_count()):
		health_icons.get_child(i).visible = i < new_health
	
func _on_player_died():
	AudioManager.play_dead()
	is_drawing = false
	stroke_points.clear()
	draw_line.clear_points()
	
	game_over_screen.show()
	spawn_timer.stop()
	boss_timer.stop()
	get_tree().paused = true

func _on_spawn_timer_timeout():
	var spawn_count = randi_range(1, 3)

	for i in range(spawn_count):
		var spawn_pos = find_spawn_position()

		if spawn_pos == null:
			continue

		var available_mobs = [
			normal_mob_scene,
			normal_mob_scene,
			normal_mob_scene,
			ranged_mob_scene,
			ranged_mob_scene,
			bomber_mob_scene
		]

		var selected_mob_scene = available_mobs.pick_random()
		var new_mob = selected_mob_scene.instantiate()

		new_mob.position = to_local(spawn_pos)
		new_mob.mob_died.connect(_on_mob_died)

		add_child(new_mob)


func _on_retry_button_pressed():
	get_tree().paused = false
	get_tree().reload_current_scene()

func _input(event): #hàm để vẽ 
	#Thêm 2 hàng fix lỗi chết vẫn vẽ được. 
	if get_tree().paused == true or not is_instance_valid(player):
		return
		
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT: #bấm chuột trái bắt đầu vẽ
		if event.pressed == true:
			is_drawing = true
			stroke_points.clear() 
			draw_line.clear_points() 
			stroke_points.append(event.position)
			draw_line.add_point(event.position)
			
		elif event.pressed == false:
			is_drawing = false
			stroke_points.append(event.position)
			
			# kiểm tra độ dài nét vẽ tránh click nhầm
			if stroke_points.size() >= 3:
				var symbol = recognize_gesture(stroke_points)
				
				if symbol != "":
					if is_instance_valid(player):
						player.attack(symbol) 
					
			draw_line.clear_points()

	#Ghi lại điểm vẽ
	elif event is InputEventMouseMotion and is_drawing == true:
		stroke_points.append(event.position) 
		draw_line.add_point(event.position)
		
func recognize_gesture(points: Array) -> String:
	if points.size() < 3:
		return ""
		
	var p_start = points[0]
	var p_end = points[points.size() - 1]
	
	# Tìm khung bao quanh nét vẽ
	var min_x = p_start.x; var max_x = p_start.x
	var min_y = p_start.y; var max_y = p_start.y
	
	for p in points:
		if p.x < min_x: min_x = p.x
		if p.x > max_x: max_x = p.x
		if p.y < min_y: min_y = p.y
		if p.y > max_y: max_y = p.y
		
	var dx = max_x - min_x
	var dy = max_y - min_y
	
	# Chống click nhầm (nếu quẹt ngắn dưới 25px thì bỏ qua)
	if dx < 25 and dy < 25:
		return ""
		
	# Đo độ võng xuống cho chữ "v" (đáy max_y phải thấp hơn hẳn CẢ điểm đầu và điểm cuối)
	var v_depth = min(max_y - p_start.y, max_y - p_end.y)
	
	# Đo độ nhọn lên cho dấu "^" (đỉnh min_y phải cao hơn hẳn CẢ điểm đầu và điểm cuối)
	var caret_height = min(p_start.y - min_y, p_end.y - min_y)
	
	# Ngưỡng gấp khúc tối thiểu (giúp phân biệt chữ v/^ thật với nét thẳng vẽ hơi run tay)
	var min_bend = max(20.0, max(dx, dy) * 0.25)
	
	# 1. Kiểm tra chữ V và dấu Mũ TRƯỚC (bất kể vẽ hẹp, rộng hay lệch cạnh vẫn trúng!)
	if v_depth >= min_bend and v_depth > caret_height:
		return "v"
	elif caret_height >= min_bend and caret_height > v_depth:
		return "^"
		
	# 2. Nếu không gấp khúc -> Nó là nét thẳng (- hoặc |)
	if dx >= dy:
		return "-"
	else:
		return "|"

func _on_mob_died(death_position): #đếm số lượng quái để spawn item
	if is_boss_fight == true:
		return
	kill_count += 1 
	if kill_count % 10 == 0:
		drop_random_item(death_position)

func drop_random_item(drop_pos):

	var available_items = [
		item_heart_scene, item_heart_scene, 
		item_shield_scene, item_shield_scene, 
		item_book_scene
	]
	
	var selected_item_scene = available_items.pick_random() #lấy item ngẫu nhiên
	
	var new_item = selected_item_scene.instantiate() #tạo item bỏ vào chỗ báo con quái chết
	new_item.global_position = drop_pos
	call_deferred("add_child", new_item)


func _on_boss_timer_timeout() -> void:
	print("=== ĐÃ ĐỦ THỜI GIAN: NGỪNG SPAWN QUÁI & HIỆN SÁCH TRIỆU HỒI! ===")
	
	boss_progress_bar.value = boss_progress_bar.max_value
	spawn_timer.stop()
	is_boss_fight = true
	
	if is_instance_valid(player):
		var summon_book = item_book_scene.instantiate()
		summon_book.position = to_local(book_spawn_point.global_position)
		summon_book.book_picked_up.connect(_on_summon_book_picked_up)
		add_child(summon_book)
		summon_book.make_attract_mode()
		tracked_book = summon_book

func is_valid_spawn_position(world_pos: Vector2) -> bool:
	var cell = dungeon_map.local_to_map(
		dungeon_map.to_local(world_pos))

	var tile_data = dungeon_map.get_cell_tile_data(cell)

	# Không có tile: nằm ngoài bản đồ
	if tile_data == null:
		return false

	# Tile có collision: không được sinh quái
	if tile_data.get_collision_polygons_count(0) > 0:
		return false
	return true
	
func find_spawn_position() -> Variant:
	var max_attempts = 30
	var spawn_distance = 1000.0
	var survival_min_y: float = $StairSeal.global_position.y + 64.0

	for i in range(max_attempts):
		var angle = randf() * TAU
		var direction = Vector2.RIGHT.rotated(angle)

		var spawn_pos = player.global_position \
			+ direction * spawn_distance

		if spawn_pos.y > survival_min_y and is_valid_spawn_position(spawn_pos):
			return spawn_pos

	return null
  
func _on_summon_book_picked_up() -> void:
	tracked_book = null
	book_arrow.hide()
	boss_progress_bar.hide()

	var seal_collision: CollisionShape2D = $StairSeal/CollisionShape2D
	var seal_visual: ColorRect = $StairSeal/CollisionShape2D/ColorRect
	var seal_material := seal_visual.material as ShaderMaterial

	# Sóng quét của sách chạy trong 0,5 giây.
	await get_tree().create_timer(0.5, false).timeout

	var fade := create_tween()
	fade.tween_property(seal_material, "shader_parameter/seal_opacity", 0.0, 0.35)
	await fade.finished

	seal_visual.hide()
	seal_collision.set_deferred("disabled", true)
	AudioManager.stop_bgm()

func _on_boss_defeated():
	AudioManager.play_victory()
	print("CHIẾN THẮNG! Đã hạ gục Boss!")
	await get_tree().create_timer(0.8, false).timeout
	
	# Kiểm tra chắc chắn người chơi không bị chết đúng vào 0.8 giây đó
	if not get_tree().paused and is_instance_valid(player) and player.health > 0:
		is_drawing = false
		stroke_points.clear()
		draw_line.clear_points()
		victory_screen.show()
		get_tree().paused = true


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main_menu.tscn")


func _on_main_menu_button_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main_menu.tscn")

func clear_drawing():
	is_drawing = false
	stroke_points.clear()
	draw_line.clear_points()

func _on_pause_button_pressed() -> void:
	$PauseMenu.open_pause()


func _on_boss_room_trigger_body_entered(body: Node2D) -> void:
	if body != player:
		return

	$BossRoomTrigger.set_deferred("monitoring", false)

	var gate_visual: ColorRect = $BossRoomGate/CollisionShape2D/ColorRect
	var gate_material := gate_visual.material as ShaderMaterial

	gate_material.set_shader_parameter("seal_opacity", 0.0)
	$BossRoomGate.show()
	$BossRoomGate/CollisionShape2D.set_deferred("disabled", false)

	var fade := create_tween()
	fade.set_trans(Tween.TRANS_SINE)
	fade.tween_property(gate_material, "shader_parameter/seal_opacity", 1.0, 0.45)
	await fade.finished
	await _play_summoning_intro()
	print("Player đã vào phòng boss")


func _play_summoning_intro() -> void:
	var seal: Sprite2D = $Decorations/TheSeal
	var seal_light: PointLight2D = $Decorations/TheSeal/PointLight2D
	var seal_material := seal.material as ShaderMaterial
	var player_camera: Camera2D = $Player/Camera2D
	var spawn_position: Vector2 = boss_spawn_point.global_position
	var focus := seal.global_position.lerp(spawn_position, 0.5)
	var intro_camera := Camera2D.new()
	intro_camera.zoom = player_camera.zoom
	intro_camera.position = to_local(player_camera.get_screen_center_position())
	add_child(intro_camera)
	intro_camera.make_current()

	var pan := create_tween().set_trans(Tween.TRANS_SINE)
	pan.tween_property(intro_camera, "global_position", focus, 0.55)
	await pan.finished

	var charge_duration := 1.45
	var charge := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var tint_seal := func(amount: float) -> void:
		seal_material.set_shader_parameter("charge", amount)
	charge.tween_method(tint_seal, 0.0, 1.0, charge_duration)
	charge.tween_property(seal_light, "energy", 1.65, charge_duration - 0.25).set_delay(0.25)
	var motes := _add_summoning_motes(charge, seal.global_position, charge_duration)
	await charge.finished
	motes.queue_free()

	var smoke = SUMMONING_SMOKE_SCENE.instantiate()
	smoke.position = to_local(spawn_position)
	add_child(smoke)
	var boss = boss_scene.instantiate()
	boss.position = to_local(spawn_position)
	boss.boss_defeated.connect(_on_boss_defeated)
	add_child(boss)
	AudioManager.play_boss()

	var fight_zoom := Vector2(0.35, 0.35)
	var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	reveal.tween_property(seal_light, "energy", 1.0, 0.45)
	reveal.tween_property(intro_camera, "zoom", fight_zoom, 1.5)
	var follow_player := func(weight: float) -> void:
		intro_camera.global_position = focus.lerp(player_camera.global_position, weight)
	reveal.tween_method(follow_player, 0.0, 1.0, 1.5)
	await reveal.finished
	player_camera.zoom = fight_zoom
	player_camera.make_current()
	intro_camera.queue_free()


func _add_summoning_motes(tween: Tween, seal_position: Vector2, duration: float) -> Node2D:
	var motes := Node2D.new()
	add_child(motes)

	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	for index in range(24):
		var angle := TAU * float(index) / 24.0
		var radius := randf_range(150.0, 320.0)
		var delay := randf_range(0.0, 0.40)
		var mote := Sprite2D.new()
		mote.texture = SUMMONING_MOTE_TEXTURE
		mote.material = material
		mote.scale = Vector2.ONE * randf_range(0.12, 0.28)
		mote.z_index = 2
		mote.modulate = Color(1.0, 0.68, 0.22, 0.0)
		motes.add_child(mote)
		tween.tween_method(
			_move_summoning_mote.bind(mote, seal_position, angle, radius),
			0.0, 1.0, duration - delay
		).set_delay(delay)
	return motes


func _move_summoning_mote(progress: float, mote: Sprite2D, seal_position: Vector2, angle: float, radius: float) -> void:
	var spiral := Vector2.from_angle(angle + progress * 1.7) * radius * (1.0 - progress)
	mote.global_position = seal_position + spiral
	mote.modulate.a = smoothstep(0.0, 0.20, progress) * (1.0 - smoothstep(0.82, 1.0, progress))
