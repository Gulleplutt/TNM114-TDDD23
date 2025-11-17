extends CharacterBody2D

@export var speed: float = 300.0         # max movement speed
@export var accel: float = 850.0         # acceleration
@export var friction: float = 1000.0     # deceleration
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var dust: AnimatedSprite2D = $Dust
@onready var barksound: AudioStreamPlayer2D = $Bark
@export var bark_cooldown: float = 1.0   # how often the dog can bark
@export var bark_duration: float = 0.5   # how long the bark "cone" exists
@onready var wet_sprite = $Wet
@onready var step_sound = $StepSound
@export var base_step_delay: float = 0.05  # smallest step delay
var step_timer: float = 0.0
@onready var helparrows = $HelpContainer

var bark_timer: float = 0.0
var can_bark: bool = true
var sprite_dir = "hor"
var facing_dir: Vector2 = Vector2.RIGHT
var accelerating : bool = false
var dust_playing = false
var input_vec = Vector2.ZERO
var last_input = Vector2.ZERO
var base_dir = ""
var dust_base = ""
var is_in_water = false

@onready var bark_area = $BarkArea 
var vel: Vector2 = Vector2.ZERO   # smoothed velocity

@export var boost_multiplier: float = 1.7   # how much faster
@export var boost_duration: float = 2.0     # seconds
var boost_timer: float = 0.0
@export var boosting: bool = false
@export var barking : bool = false

@onready var cam = $Camera

@onready var trail: Line2D = $Trail
@export var trail_length: int = 60     # how many points to keep
@export var trail_fade_speed: float = 2.0 # how fast it fades
@export var last_trail_pos : Vector2
var trail_points := []

func _ready():
	# Connect BarkArea's signal
	bark_area.body_entered.connect(_on_bark_hit)
	bark_area.get_node("BarkVisual").visible = false
	dust.visible = false
	wet_sprite.visible = false
	sprite.z_index = 1
	
	cam.zoom = Vector2(1.4, 1.4) # zoom in a little
	cam.limit_left = 10
	cam.limit_top = 10
	cam.limit_right = get_viewport_rect().size.x - 10
	cam.limit_bottom = get_viewport_rect().size.y - 10
	
	trail.clear_points()
	
	if has_node("DetectionArea"):
		var detection_area = $DetectionArea
		detection_area.area_entered.connect(_on_area_entered)
		detection_area.area_exited.connect(_on_area_exited)
		
		
	helparrows.visible = true	
	await get_tree().create_timer(10.0).timeout
	helparrows.visible = false


func _physics_process(delta):
	
	# input och hastighet
	input_vec = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if input_vec != Vector2.ZERO:
		last_input = input_vec	
	var target_vel = input_vec.normalized() * speed
	
	facing_dir = last_input.normalized() # till sprite
	
	# boost
	if Input.is_action_just_pressed("boost") and not boosting:
		_start_boost()
	if boosting:
		boost_timer -= delta
		if boost_timer <= 0:
			_end_boost()
	
	# Interpolera vel
	if target_vel.length() > 0:
		vel = vel.move_toward(target_vel, accel * delta)
	else:
		vel = vel.move_toward(Vector2.ZERO, friction * delta)
	
	# Kolla om accelerating
	if (target_vel - vel) == Vector2(0,0):
		accelerating = false
	else:
		accelerating = true
	
	# --- animationer
	var dir_name : String = _get_direction_name(facing_dir)
	
	# Base animation name (without flip)
	sprite.flip_h = false
	sprite.flip_v = false
	dust.flip_h = false
	dust.position = Vector2(0.0, 0.0)
	
	flip_sprite(dir_name) # ändrar base_dir och dust_base
	play_animation() # spelar rätt animation
	
	# Kör fysik
	velocity = vel
	move_and_slide()
	add_trail()
	
	# Handle barking
	if Input.is_action_just_pressed("ui_accept") and can_bark:  # e.g. SPACE mapped to ui_accept
		_bark()
	if not can_bark:
		bark_timer -= delta
		if bark_timer <= 0:
			can_bark = true
	
	# --- Step sound ---
	_play_step_sound(delta)
# end _physics_process

func _play_step_sound(delta: float) -> void:
	if vel.length() > 100:  # Only if moving somewhat fast
		step_timer -= delta
	
		# Step delay shortens with speed
		var current_delay = min(base_step_delay * (700 / vel.length()), 0.5)
		
		if step_timer <= 0.0:
			step_sound.pitch_scale = randf_range(0.9, 1.0)  # add variation
			step_sound.play()
			step_timer = current_delay
		
	else:
		step_timer = 0.0  # reset when stopped

func _get_direction_name(dir : Vector2) -> String:
	
	var angle = dir.angle()  # radians
	var deg = rad_to_deg(angle)
	
	# Normalize angle between 0–360
	if deg < 0:
		deg += 360
	# Split into 8 slices (45° each)
	if deg >= 337.5 or deg < 22.5:
		return "right"
	elif deg < 67.5:
		return "down_right"
	elif deg < 112.5:
		return "down"
	elif deg < 157.5:
		return "down_left"
	elif deg < 202.5:
		return "left"
	elif deg < 247.5:
		return "up_left"
	elif deg < 292.5:
		return "up"
	else:
		return "up_right"

func flip_sprite(dir_name : String):
	match dir_name:
		"right":
			base_dir = "left" # reuse left
			sprite.flip_h = true
			dust.flip_h = true
			dust_base = "left"
			dust.position = Vector2(-10.0, 0.0)
		"left":
			base_dir = "left"
			dust_base = "left"
			dust.position = Vector2(10.0, 0.0)
		"up":
			base_dir = "up"
			dust_base = "up"
			dust.position = Vector2(0.0, 22.0)
		"down":
			base_dir = "down"
			dust_base = "down"
			dust.position = Vector2(0.0, -22.0)
		"up_right":
			base_dir = "up_right"
			dust_base = "up_right"
		"up_left":
			base_dir = "up_right"  # reuse up_right
			sprite.flip_h = true
			dust.flip_h = true
			dust_base = "up_right"
		"down_right":
			base_dir = "down_right"
			dust_base = "down_right"
		"down_left":
			base_dir = "down_right" # reuse down_right
			sprite.flip_h = true
			dust.flip_h = true
			dust_base = "down_right"

func play_animation():
	if vel.length() > 10:
		if accelerating:
			if not dust_playing:
				dust.visible = true
				dust.play(dust_base + "_dust")
				dust_playing = true
			else:
				# <-- force update dust animation when direction changes
				if dust.animation != dust_base + "_dust":
					dust.play(dust_base + "_dust")
		else:
			if dust_playing:
				dust.stop()
				dust_playing = false
				dust.visible = false
		
		sprite.play(base_dir + "_run")
		var speed_ratio = 0.7 * vel.length() / speed
		sprite.speed_scale = lerp(0.5, 2.0, clamp(speed_ratio, 0, 1))
		dust.speed_scale = lerp(0.5, 2.0, clamp(speed_ratio, 0, 1))
	else:
		# Idle always loops at 2 FPS
		sprite.play(base_dir + "_idle")
		sprite.speed_scale = 2.0 / sprite.sprite_frames.get_frame_count(base_dir + "_idle")
		if dust_playing:
			dust.stop()
			dust_playing = false
			dust.frame = 0
			dust.visible = false
	# -----------

func _on_bark_hit(body):
	print("Bark hit:", body)
	if body is Sheep and body.blackboard:
		
		body.blackboard.set_var("bark_alerted", true)

func _bark():
	# Rotate bark_area to face the direction player is facing
	#print(facing_dir.angle())
	bark_area.rotation = facing_dir.angle() + PI
	
	# Show the bark cone briefly
	barking = true
	bark_area.monitoring = true
	var visual = bark_area.get_node("BarkVisual")
	
	if bark_area.has_node("BarkVisual"):
		visual.visible = true
		visual.frame = 0
		await get_tree().process_frame 
		visual.play("bark")
		barksound.play()
	
	# Hide it again after bark_duration
	get_tree().create_timer(bark_duration).timeout.connect(func():
		bark_area.monitoring = false
		visual.visible = false
		barking = false
	)
	can_bark = false
	bark_timer = bark_cooldown

func _start_boost():
	boosting = true
	boost_timer = boost_duration
	speed *= boost_multiplier
	accel *= boost_multiplier

func _end_boost():
	boosting = false
	speed /= boost_multiplier
	accel /= boost_multiplier

func upgrade_speed(amount: float = 50.0):
	speed += amount
	accel += amount * 2  # optional: scale acceleration too
	print("Dog speed upgraded! New speed:", speed)

func upgrade_bark_area(scale_amount: float = 0.2):
	bark_area.scale += Vector2.ONE * scale_amount
	print("Bark area upgraded! New scale:", bark_area.scale)

func add_trail():
	#--------------- trail
	# Add trail point when moving
	if vel.length() > 50:
		trail_points.append(global_position)
		if trail_points.size() > trail_length:
			trail_points.pop_front()
	else:
		# slowly clear trail when stopped
		if trail_points.size() > 0:
			trail_points.pop_front()

	# Convert global → local positions so Line2D stays aligned
	var local_points := []
	for p in trail_points:
		local_points.append(trail.to_local(p))
	trail.points = local_points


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
		
