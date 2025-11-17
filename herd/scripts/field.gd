extends Node2D

@onready var groundPoly = $Ground/GroundPoly
@onready var groundCS = $Ground/GroundColShape

@onready var waterPoly = $Water/WaterPoly
@onready var waterCS = $Water/WaterColShape

@onready var topFence = $Fences/FenceCSTop
@onready var leftFence = $Fences/FenceCSLeft
@onready var bottomFence = $Fences/FenceCSBottom

@onready var help_sheep = $HelpSheep

@onready var hay = $Hay

var waterNW : Vector2
var waterNE : Vector2
var waterSE : Vector2
var waterSW : Vector2

@export var VPsize : Vector2i

func _ready():
	$Ground.add_to_group("Ground")
	$Water.add_to_group("Water")
	$Fences.add_to_group("Fences")
	$Forest.add_to_group("Forest")
	$Hay.add_to_group("Hay")
	
	# seed the RNG
	var rng = RandomNumberGenerator.new()
	rng.randomize()

	VPsize = get_viewport_rect().size
	
	# generate water polygon
	generate_water(rng)
	
	get_window().size_changed.connect(update_limits)
	update_limits()
	
	
	await get_tree().create_timer(5.0).timeout
	help_sheep.visible = true	
	await get_tree().create_timer(10.0).timeout
	help_sheep.visible = false


func update_limits(): # kallas vid window resize
	
	var right_limit = VPsize.x
	var left_limit = 0
	var bottom_limit = VPsize.y * 0.85
	var upper_limit = 0
	
	groundPoly.polygon = [
		Vector2(left_limit, upper_limit),
		Vector2(right_limit, upper_limit),
		Vector2(right_limit, bottom_limit),
		Vector2(left_limit, bottom_limit)
	]
	
	var ground_rect = RectangleShape2D.new()
	ground_rect.size = Vector2(right_limit - left_limit, bottom_limit - upper_limit)
	groundCS.shape = ground_rect
	groundCS.position = Vector2(
		(left_limit + right_limit) / 2.0,
		(upper_limit + bottom_limit) / 2.0
	)
	
	waterPoly.polygon = [
		waterNW, waterNE, waterSE, waterSW
	]
	
	var water_rect = RectangleShape2D.new()
	water_rect.size = Vector2(waterNE.x - waterNW.x, waterSE.y - waterNE.y)
	waterCS.shape = water_rect
	waterCS.position = Vector2(
		(waterNE.x + waterNW.x) / 2.0,
		(waterNW.y + waterSE.y) / 2.0
	)
	
	print("window:   ", get_window().size)
	print("scene:    ", VPsize)

func generate_water(rng: RandomNumberGenerator):
	# pick a random rectangle size for the pond
	var pond_width = rng.randi_range(80, 500)
	var pond_height = rng.randi_range(80, 500)

	# center position near the middle of the window
	var pond_center = Vector2(rng.randi_range(VPsize.x/3, VPsize.x*2/3),rng.randi_range(VPsize.y/3, VPsize.y*2/3))

	# compute corners
	waterNW = Vector2(-pond_width/2, -pond_height/2)
	waterNE = Vector2( pond_width/2, -pond_height/2)
	waterSE = Vector2( pond_width/2,  pond_height/2)
	waterSW = Vector2(-pond_width/2,  pond_height/2)
	
	$Water.position = Vector2(pond_center.x, pond_center.y)


func _on_barn_body_entered(body: Node2D) -> void:
	pass # Replace with function body.
