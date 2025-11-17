extends CharacterBody2D

@export var player: Node2D
@export var wander_speed: float = 30
@export var flee_speed: float = 150
@export var flee_distance: float = 120
@export var herd_strength: float = 0.2
@export var idle_chance: float = 0.4
@export var idle_time_range: Vector2 = Vector2(1.0, 3.0)
@export var step_distance_range: Vector2 = Vector2(40, 120)
@export var flip_cooldown: float = 0.5

@export var flee_cooldown_range: Vector2 = Vector2(1.5, 3.0) # how long sheep keeps fleeing

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var target_position: Vector2
var ground_area: Area2D
var water_area: Area2D
var rng = RandomNumberGenerator.new()
var flip_timer: float = 0.0

var is_idle: bool = false
var idle_timer: float = 0.0
var is_fleeing: bool = false
var flee_timer: float = 0.0


func _ready() -> void:
	rng.randomize()
	ground_area = get_tree().get_first_node_in_group("Ground")
	water_area = get_tree().get_first_node_in_group("Water")
	pick_new_step()


func _physics_process(delta: float) -> void:
	if not player:
		return
	
	var to_player = player.global_position - global_position
	
	# --- Handle flee state ---
	if is_fleeing:
		flee_timer -= delta
		var flee_dir = -to_player.normalized()
		velocity = flee_dir * flee_speed
		move_and_slide()

		# Calm down after timer ends
		if flee_timer <= 0:
			is_fleeing = false
			pick_new_step()
		return
		
	
		
	# --- Trigger fleeing if dog gets too close ---
	if to_player.length() < flee_distance:
		is_fleeing = true
		flee_timer = rng.randf_range(flee_cooldown_range.x, flee_cooldown_range.y)
		return

	# --- Idle state ---
	if is_idle:
		idle_timer -= delta
		if idle_timer <= 0:
			is_idle = false
			pick_new_step()
		return
	
	# --- Wander / Herd ---
	var dir = (target_position - global_position).normalized()
	
	# Blend with herd pull
	var herd_center = get_herd_center()
	if herd_center != Vector2.ZERO:
		var to_herd = (herd_center - global_position).normalized()
		dir = (dir * (1.0 - herd_strength) + to_herd * herd_strength).normalized()
	
	velocity = dir * wander_speed
	move_and_slide()
	
	# If reached target → maybe idle or pick new step
	if global_position.distance_to(target_position) < 10:
		if rng.randf() < idle_chance:
			is_idle = true
			idle_timer = rng.randf_range(idle_time_range.x, idle_time_range.y)
			velocity = Vector2.ZERO
		else:
			pick_new_step()
	
	# Avoid water
	if water_area.get_overlapping_bodies().has(self):
		pick_new_step()
		
	flip_timer -= delta
	if velocity.x < 0 and abs(velocity.x) > abs(velocity.y) and flip_timer <= 0:
		sprite.flip_h = true
		flip_timer = flip_cooldown
	elif velocity.x > 0 and abs(velocity.x) > abs(velocity.y) and flip_timer <= 0:
		sprite.flip_h = false
		flip_timer = flip_cooldown
	elif velocity.y > 0 and abs(velocity.x) < abs(velocity.y) and flip_timer <= 0:
		sprite.play("idle_up")
		flip_timer = flip_cooldown
		
	


func pick_new_step() -> void:
	if not ground_area:
		print("❌ Sheep has no ground_area yet")
		return
	
	var collision_shape: CollisionShape2D = ground_area.get_node("CollisionShape2D")
	if not collision_shape:
		print("❌ Ground area has no CollisionShape2D")
		return
	
	var extents = collision_shape.shape.extents
	var center = collision_shape.global_position
	var top_left = center - extents
	var bottom_right = center + extents
	
	# Pick a short random step
	var angle = rng.randf_range(0, TAU)
	var step_len = rng.randf_range(step_distance_range.x, step_distance_range.y)
	var offset = Vector2(cos(angle), sin(angle)) * step_len
	
	target_position = global_position + offset
	target_position.x = clamp(target_position.x, top_left.x, bottom_right.x)
	target_position.y = clamp(target_position.y, top_left.y, bottom_right.y)


func get_herd_center() -> Vector2:
	var sheep_nodes = get_tree().get_nodes_in_group("Sheep")
	if sheep_nodes.size() <= 1:
		return Vector2.ZERO
	
	var sum = Vector2.ZERO
	var count = 0
	for s in sheep_nodes:
		if s == self:
			continue
		sum += s.global_position
		count += 1
	
	if count == 0:
		return Vector2.ZERO
	return sum / count

func scare_from(source_pos: Vector2): #till bark, verkar itne fungera
	var to_source = source_pos - global_position
	is_fleeing = true
	flee_timer = rng.randf_range(flee_cooldown_range.x, flee_cooldown_range.y)
	
	# Run away from bark source immediately
	var flee_dir = -to_source.normalized()
	velocity = flee_dir * flee_speed
