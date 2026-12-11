extends CharacterBody2D

@onready var animated_sprite = $AnimatedSprite2D
@onready var footstep_audio = $FootstepAudio
@onready var spell_audio = $SpellAudio
@onready var hurt_audio = $HurtAudio
@onready var pickup_audio = $PickupAudio
@onready var magic_blast_audio = $MagicBlastAudio

const SPELL_SOUNDS = [
	preload("res://audio/sfx/spells/spell.1.wav"),
	preload("res://audio/sfx/spells/spell.2.wav")
]
const ATTACK_ANIMATIONS: Array[StringName] = [
	&"attack_1_down",
	&"attack_2_down",
	&"attack_3_down",
]
const FOOTSTEP_SOUNDS = [
	preload("res://audio/sfx/footsteps/step.1.wav"),
	preload("res://audio/sfx/footsteps/step.2.wav"),
	preload("res://audio/sfx/footsteps/step.3.wav"),
	preload("res://audio/sfx/footsteps/step.4.wav")
]

const HURT_SOUNDS = preload("res://audio/sfx/hurt/hurt.wav")
const PICKUP_SOUND = preload("res://audio/sfx/pickup/pickup.wav")
const MAGIC_BLAST_SOUND = preload("res://audio/sfx/explode/magicblast.wav")

signal health_changed(new_health)
signal player_died

var health = 3 
var is_hurt = false
const HIT_STUN_DURATION := 0.15
const HIT_INVULNERABILITY_DURATION := 1.2
const HIT_FLASH_INTERVAL := 0.16

const ENEMY_LAYER := 3
const PLAYER_SOLID_LAYER := 4

var is_passing_through_enemies := false

var hit_stun_left := 0.0
var hit_invulnerability_left := 0.0

var is_transitioning = false
var is_attacking = false # Khóa di chuyển khi đang vẽ/đánh
var last_attack_animation: StringName
var attack_animation_queued := false

var max_health = 3 #này phụ cho item hồi máu thoi 
var is_shielded = false #kiểm tra khiên
var shield_duration = 5.0
var shield_time_left = 0.0

var walk_speed = 600
var run_speed = 1000

var knockback_velocity = Vector2.ZERO # Vận tốc bị đẩy lùi khi trúng đòn Boss

#2 hàm bổ sung cho thanh thời gian của khiên
func _ready():
	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.animation_finished.connect(_on_attack_animation_finished)
	$ShieldBar.max_value = shield_duration
	$ShieldBar.step = 0.01
	$ShieldBar.hide()

func _process(delta):
	if is_shielded:
		shield_time_left -= delta
		$ShieldBar.value = shield_time_left
		
		if shield_time_left <= 0:
			is_shielded = false
			$ShieldBar.hide()
			queue_redraw()

func _physics_process(delta):
	_update_hit_timers(delta)
	_update_enemy_collision()
	var direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	# Kiểm tra xem có đang đè phím chạy không (cần setup "run" trong Input Map)
	var current_speed = walk_speed
	if Input.is_action_pressed("run"):
		current_speed = run_speed
		
	if knockback_velocity.length() > 10.0:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 3200.0 * delta)
	elif hit_stun_left > 0.0:
		velocity = Vector2.ZERO
	elif is_attacking:
		velocity = direction * (current_speed * 0.3) # Đang đánh thì tốc độ di chuyển còn 30%
	else:
		velocity = direction * current_speed # Bình thường
		
	move_and_slide()
	
	if is_hurt or is_transitioning or is_attacking:
		return

	if velocity.is_zero_approx():
		animated_sprite.play(&"idle")
	elif current_speed == run_speed:
		if animated_sprite.animation == &"walking2":
			is_transitioning = true
			animated_sprite.play(&"walk_to_run_down")
		else:
			animated_sprite.play(&"running")
	else:
		if animated_sprite.animation == &"running":
			is_transitioning = true
			animated_sprite.play(&"run_to_walk_down")
		else:
			animated_sprite.play(&"walking2")

func _on_frame_changed():
	# Không phát tiếng bước chân khi nhân vật đứng yên
	if get_real_velocity().length() < 5.0:
		return

	match animated_sprite.animation:
		"walking2":
			if animated_sprite.frame in [0, 3]:
				play_footstep()

		"running":
			if animated_sprite.frame in [1, 3]:
				play_footstep()

#sounds processing
func play_footstep():
	footstep_audio.stream = FOOTSTEP_SOUNDS.pick_random()
	footstep_audio.pitch_scale = randf_range(0.9, 1.1)
	footstep_audio.play()
	
func play_spell():
	spell_audio.stream = SPELL_SOUNDS.pick_random()
	spell_audio.pitch_scale = randf_range(0.85, 1.15)
	spell_audio.play()
	
func play_hurt():
	hurt_audio.stream = HURT_SOUNDS
	hurt_audio.pitch_scale = randf_range(0.85, 1.15)
	hurt_audio.play()
	
func play_pickup():
	pickup_audio.stream = PICKUP_SOUND
	pickup_audio.pitch_scale = randf_range(0.95, 1.05)
	pickup_audio.play()
	
func play_magic_blast():
	magic_blast_audio.stream = MAGIC_BLAST_SOUND
	magic_blast_audio.pitch_scale = randf_range(0.95, 1.05)
	magic_blast_audio.play()

func take_damage() -> void:
	if health <= 0 or is_shielded or has_hit_invulnerability():
		return

	hit_invulnerability_left = HIT_INVULNERABILITY_DURATION
	hit_stun_left = HIT_STUN_DURATION
	is_attacking = false
	attack_animation_queued = false

	play_hurt()
	health -= 1
	health_changed.emit(health)

	if health <= 0:
		player_died.emit()
		die()
		return

	is_hurt = true
	animated_sprite.play("hurt2")
		
func die():
	print("Game Over!")
	# Dừng hoạt động của Player
	set_physics_process(false)

	# Tắt va chạm
	$CollisionShape2D.set_deferred("disabled", true)

	# Ẩn hình ảnh nhân vật
	$AnimatedSprite2D.hide()
	$Sprite2D.hide()
	$ShieldBar.hide()
		
func attack(symbol: String):
	play_spell()
	# enemies là để nhắm vào những con quái trên map
	var all_enemies = get_tree().get_nodes_in_group("enemies")
	
	for enemy in all_enemies:
		if is_enemy_on_screen(enemy): # kiểm tra quái có trên màn hình không
			enemy.check_symbol(symbol)
		
	if is_hurt or is_transitioning:
		return
	if is_attacking:
		attack_animation_queued = true
		return

	play_random_attack_animation()

func play_random_attack_animation() -> void:
	var available_animations := ATTACK_ANIMATIONS.duplicate()
	available_animations.erase(last_attack_animation)
	last_attack_animation = available_animations.pick_random()

	is_attacking = true
	animated_sprite.play(last_attack_animation)

func _on_attack_animation_finished() -> void:
	if animated_sprite.animation == &"hurt2":
		is_hurt = false
		return
	if is_transitioning:
		is_transitioning = false
		return
	if not is_attacking:
		return

	if attack_animation_queued:
		attack_animation_queued = false
		play_random_attack_animation()
	else:
		is_attacking = false
			
# Hàm phụ để giúp Godot biết cách sắp xếp quái theo khoảng cách gần -> xa
func sort_by_distance(a, b):
	var dist_a = global_position.distance_squared_to(a.global_position)
	var dist_b = global_position.distance_squared_to(b.global_position)
	return dist_a < dist_b

# Hàm hồi máu
func heal():
	# Chỉ hồi máu khi số máu hiện tại đang nhỏ hơn máu tối đa
	if health < max_health:
		health += 1
		health_changed.emit(health) 
		play_pickup()
		return true # Trả về true là ăn được tim
	else:
		return false # Trả về false là không ăn được tim

#Hàm khiên	
func activate_shield():
	play_pickup()
	is_shielded = true
	shield_time_left = shield_duration # nếu đang có sẵn khiên thì hồi lại tg
	$ShieldBar.value = shield_duration
	$ShieldBar.show()
	queue_redraw() 
	
func _draw(): #vẽ tạm cái khiên ngu ngu nữa sửa sau
	if is_shielded == true:
		var shield_color = Color(0.2, 0.5, 1.0, 0.4)
		draw_circle(Vector2.ZERO, 60.0, shield_color)
		
		draw_arc(Vector2.ZERO, 60.0, 0, 2*PI, 30, Color(0.0, 0.8, 1.0), 3.0)
		
#item sách
func use_magic_book():
	play_magic_blast()
	play_pickup()
	print("Kích hoạt Sách Phép! Quét sạch quái vật!")
	
	var shockwave = Sprite2D.new() #vẽ đỡ hiệu ứng item sách nữa sửa sau
	# Lấy tạm hình tròn trắng
	shockwave.texture = preload("res://smoke_explosion/circle_32.png") 
	shockwave.modulate = Color(1.0, 0.8, 0.0, 0.8) 
	shockwave.global_position = global_position
	get_parent().add_child(shockwave)
	
	#phóng to vòng tròn ra gấp 100 lần trong 0.5 giây
	var tween = create_tween()
	tween.tween_property(shockwave, "scale", Vector2(100.0, 100.0), 0.5)
	#phóng xong ròi cho mờ dần
	tween.parallel().tween_property(shockwave, "modulate", Color(1.0, 0.8, 0.0, 0.0), 0.5)
	tween.tween_callback(shockwave.queue_free)
	
	var all_enemies = get_tree().get_nodes_in_group("enemies") #cho quái toàn màn hình chết hết
	for enemy in all_enemies:
		if not enemy.is_in_group("boss") and enemy.has_method("die"):
			enemy.die()
			
# Hàm kiểm tra xem con quái có đang trong màn hình không
func is_enemy_on_screen(enemy: Node2D) -> bool:
	var screen_rect = get_viewport().get_visible_rect()
	var enemy_screen_pos = enemy.get_global_transform_with_canvas().origin #tính toạ độ của quái và toạ độ của camera
	return screen_rect.has_point(enemy_screen_pos)
	
# Hàm nhận lực đẩy lùi từ tâm Boss đẩy ra phía Player
func apply_knockback(source_position: Vector2, force: float = 1200.0):
	var push_dir = source_position.direction_to(global_position)
	if push_dir == Vector2.ZERO:
		push_dir = Vector2.DOWN # Phòng trường hợp 2 tâm trùng khít nhau
	knockback_velocity = push_dir * force
	
func has_hit_invulnerability() -> bool:
	return hit_invulnerability_left > 0.0


func _update_hit_timers(delta: float) -> void:
	hit_stun_left = maxf(0.0, hit_stun_left - delta)

	if not has_hit_invulnerability():
		return

	hit_invulnerability_left = maxf(0.0, hit_invulnerability_left - delta)

	if not has_hit_invulnerability():
		animated_sprite.self_modulate.a = 1.0
		return

	var elapsed := HIT_INVULNERABILITY_DURATION - hit_invulnerability_left
	var flash_step := floori(elapsed / HIT_FLASH_INTERVAL)
	animated_sprite.self_modulate.a = 0.45 if flash_step % 2 == 0 else 1.0
	
func _update_enemy_collision() -> void:
	var should_pass := has_hit_invulnerability()

	if is_passing_through_enemies and not should_pass:
		var body_shape: CollisionShape2D = $CollisionShape2D
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = body_shape.shape
		query.transform = body_shape.global_transform
		query.collision_mask = 1 << (ENEMY_LAYER - 1)
		should_pass = not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

	if should_pass == is_passing_through_enemies:
		return

	is_passing_through_enemies = should_pass
	set_collision_mask_value(ENEMY_LAYER, not should_pass)
	set_collision_layer_value(PLAYER_SOLID_LAYER, not should_pass)
