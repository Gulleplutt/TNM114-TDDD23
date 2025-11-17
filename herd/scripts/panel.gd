extends Panel

@export var VPsize : Vector2

@onready var container : HBoxContainer = $MC/HBoxContainer
@onready var box1 : Panel = $MC/HBoxContainer/Box1
@onready var box2 : Panel = $MC/HBoxContainer/Box2
@onready var box3 : Panel = $MC/HBoxContainer/Box3
@onready var box4 : Panel = $MC/HBoxContainer/Box4
@onready var tjalfred : AnimatedSprite2D = $MC/HBoxContainer/Box4/DogSprite

func _ready() -> void:
	
	VPsize = get_viewport_rect().size
	
	# Yttre panel
	size = Vector2(VPsize.x, VPsize.y * 0.2)
	position = Vector2(0, VPsize.y * 0.8)
	

func _process(delta: float) -> void:
	#if !tjalfred.is_playing():
		#tjalfred.play("bark")
	pass
