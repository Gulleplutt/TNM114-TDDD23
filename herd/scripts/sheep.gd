extends CharacterBody2D
class_name Sheep

@export var player: CharacterBody2D	
@export var wander_speed: float = 30.0
@export var flee_speed: float = 140.0
@export var flee_distance: float = 200.0
@export var herd_strength: float = 0.4
@export var idle_chance: float = 0.3
@export var idle_time_range: Vector2 = Vector2(1.0, 2.0)
@export var step_distance_range: Vector2 = Vector2(10, 30) #osäker på alla parameters
@export var flee_cooldown_range: Vector2 = Vector2(0.5, 1.0)
var flip_cooldown: float
var has_entered_barn: bool = false

var is_in_water: bool = false
var time_in_water: float = 0.0
@export var water_death_time: float = 5.0


@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var bt_player: BTPlayer = $BTPlayer   # Adjust if your node name differs
@onready var wet_sprite = $Wet

var blackboard: Blackboard
var ground_area: Area2D
var water_area: Area2D
var fence_area: Area2D
var forest_area: Area2D
var rng = RandomNumberGenerator.new()
var flip_timer : float = 0.0
var spritedir = ""
var last_dir = ""

# Optional flee state (used by flee action)
var is_fleeing: bool = false
var flee_timer: float = 0.0

# Blackboard
var fear_level: float = 0.1
var hunger_level: float = 0.0
var grouping_level: float = 0.0
var is_eating: bool = false
@export var hunger_increase_rate: float = 0.005
@export var hunger_decrease_rate: float = 0.25

@export var can_mate: bool = true
@export var mating_cooldown_range: Vector2 = Vector2(8.0, 15.0)
var mating_cooldown: float = 0.0

var sheep_name: String = "Unnamed Sheep" 


func _ready() -> void:
	add_to_group("Sheep")
	
	print("✅ Sheep added to group:", self)

	rng.randomize()
	
	wet_sprite.visible = false
	
	$DotsButton.pressed.connect(_on_talk_button_pressed)
	
	ground_area = get_tree().get_first_node_in_group("Ground")
	water_area = get_tree().get_first_node_in_group("Water")
	fence_area = get_tree().get_first_node_in_group("Fence")
	forest_area = get_tree().get_first_node_in_group("Forest")
	
	if has_node("DetectionArea"):
		var detection_area = $DetectionArea
		detection_area.area_entered.connect(_on_area_entered)
		detection_area.area_exited.connect(_on_area_exited)
	
	#print(get_tree().get_current_scene().get_tree_string_pretty())
	#print(get_tree().get_nodes_in_group("Water"))
	
	# Get the blackboard
	if bt_player:
		blackboard = bt_player.get_blackboard()
		blackboard.set_var("bark_alerted", false)  # Initialize
		var barn_node = get_node("/root/MainScene/BarnContainer/Barn")
		if barn_node:
			blackboard.set_var("barn_position", barn_node.global_position)
		
	else:
		push_warning("No BTPlayer found on Sheep")
		
	if bt_player:
		blackboard = bt_player.get_blackboard()
		blackboard.set_var("bark_alerted", false)
		if not blackboard.has_var("fear_level"):
			blackboard.set_var("fear_level", fear_level)
		else:
			fear_level = blackboard.get_var("fear_level")
		
		if not blackboard.has_var("hunger_level"):
			blackboard.set_var("hunger_level", hunger_level)
		else:
			hunger_level = blackboard.get_var("hunger_level")
		
		if not blackboard.has_var("grouping_level"):
			blackboard.set_var("grouping_level", grouping_level)
		else:
			grouping_level = blackboard.get_var("grouping_level")
	if bt_player:
		blackboard.set_var("can_mate", can_mate)
		#blackboard.set_var("grouping_level", grouping_level)
		blackboard.set_var("mating_cooldown", mating_cooldown)
	# Animation randomization
	sprite.play("idle")
	sprite.frame = rng.randi_range(0, sprite.sprite_frames.get_frame_count("idle") - 1)


func _process(delta: float) -> void:
	update_hay_sense()
	_update_hunger(delta)
	
	flip_timer -= delta
	
	if flip_timer <= 0:
		if velocity.length() > 0:
			var abs_x = abs(velocity.x)
			var abs_y = abs(velocity.y)
			
			# Define tolerance: how close x and y must be to count as diagonal
			var diagonal_tolerance = 0.6  # smaller = stricter diagonal zone
			
			# ratio check (avoid division by zero with max(1, abs_x/abs_y))
			var ratio = abs_x / max(abs_y, 0.001)
			
			if ratio > (1.0 - diagonal_tolerance) and ratio < (1.0 + diagonal_tolerance):
				# Diagonal
				if velocity.y < 0:
					spritedir = "_ne"
				else:
					spritedir = "_se"
				sprite.flip_h = velocity.x < 0
			elif abs_x > abs_y:
				# Horizontal
				spritedir = ""
				sprite.flip_h = velocity.x > 0
			else:
				# Vertical
				spritedir = "_down" if velocity.y > 0 else "_up"
		else:
			# Not moving, keep last spritedir
			pass
		flip_timer = flip_cooldown
		
	# Choose animation
	if blackboard.get_var("bark_alerted"):
		sprite.play("jumparound")
	else:
		sprite.play("idle" + spritedir)
		
	if is_fleeing:
		flip_cooldown = 0.2
	else:
		flip_cooldown = 0.7
		
		
	if mating_cooldown > 0:
		mating_cooldown -= delta
		if mating_cooldown <= 0:
			can_mate = true
			if blackboard:
				blackboard.set_var("can_mate", true)
	if is_in_water:
		time_in_water += delta
		if time_in_water >= water_death_time:
			
			if is_instance_valid(GameManager):
				GameManager.sheep_drowned(self)
			queue_free()
	else:
		time_in_water = 0.0

	
# Called from BarkArea signal
func on_bark_hit():
	if blackboard:
		blackboard.set_var("bark_alerted", true)

func set_fleeing(state : bool):
	is_fleeing = state

func _on_talk_button_pressed():
	GameManager.stats_panel.show_sheep_stats(self)
	$DotsButton.visible = false

func is_in_forbidden_area(point: Vector2) -> bool:
	var forbidden_groups = ["Fences", "Forest", "Water"]
	if is_fleeing: 
		forbidden_groups.erase("Water")
	
	for group in forbidden_groups:
		for area in get_tree().get_nodes_in_group(group):
			if area is Area2D:
				for child in area.get_children():
					if child is CollisionShape2D:
						var shape: CollisionShape2D = child
						if shape.shape is RectangleShape2D:
							var ext = shape.shape.extents
							var rect = Rect2(area.global_position - ext, ext * 2.0)
							if rect.has_point(point):
								return true
						elif shape.shape is CircleShape2D:
							if point.distance_to(area.global_position) < shape.shape.radius:
								return true
	return false


func update_hay_sense():
	var hay_nodes: Array = get_tree().get_nodes_in_group("Hay")
	var nearest_hay: Node2D = null
	var nearest_dist: float = INF
	
	for hay in hay_nodes:
		if hay is Node2D:
			var dist: float = global_position.distance_to(hay.global_position)
			if dist < nearest_dist:
				nearest_dist = dist
				nearest_hay = hay
	
	if not blackboard:
		return
	
	if nearest_hay:
		blackboard.set_var("hay_position", nearest_hay.global_position)
		blackboard.set_var("hay_distance", nearest_dist)
	else:
		blackboard.set_var("hay_position", null)
		blackboard.set_var("hay_distance", INF)

func _update_hunger(delta: float) -> void:
	if is_eating:
		hunger_level = clamp(hunger_level - delta * hunger_decrease_rate, 0.0, 1.0)
	else:
		hunger_level = clamp(hunger_level + delta * hunger_increase_rate, 0.0, 1.0)

	if blackboard:
		blackboard.set_var("hunger_level", hunger_level)


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("Water"):
		is_in_water = true
		wet_sprite.visible = true
		#print("i vatten")
		

func _on_area_exited(area: Area2D) -> void:
	if area.is_in_group("Water"):
		is_in_water = false
		wet_sprite.visible = false
		#print("inte vatten")
		
