extends Sprite2D

@export var float_height: float = 6.0
@export var half_cycle: float = 0.75

@onready var rest_y: float = position.y
var float_tween: Tween

func _ready() -> void:
	float_tween = create_tween().set_loops()
	float_tween.set_trans(Tween.TRANS_SINE)
	float_tween.set_ease(Tween.EASE_IN_OUT)
	float_tween.tween_property(self, "position:y", rest_y - float_height, half_cycle)
	float_tween.tween_property(self, "position:y", rest_y, half_cycle)

func stop_floating() -> void:
	if float_tween != null:
		float_tween.kill()
	position.y = rest_y
