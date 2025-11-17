extends BTAction

var target_position: Vector2 = Vector2.ZERO
var idle_timer: float = 0.0
var rng = RandomNumberGenerator.new()
@export var influence_radius: float = 50.0 
@export var group_increase_rate: float = 0.02
@export var group_decrease_rate: float = 0.02

func _enter() -> void:
	rng.randomize()
	_pick_new_step()

func _tick(delta: float) -> Status:
	if not agent or not agent.player or not blackboard:
		return FAILURE

	# --- Abort Idle if player is near or has barked ---
	var to_player = agent.player.global_position - agent.global_position
	var barked = blackboard.get_var("bark_alerted", false)
	if to_player.length() < agent.flee_distance or barked:
		return FAILURE  # Switch to FleeAction
	
	
	
	# --- Idle / Wander logic ---
	var dir = Vector2.ZERO
	var to_target = target_position - agent.global_position
	if to_target.length() < 10:
		idle_timer -= delta
		if idle_timer <= 0:
			idle_timer = rng.randf_range(agent.idle_time_range.x, agent.idle_time_range.y)
			_pick_new_step()
	else:
		dir = to_target.normalized()

	# --- Herd pull & Grouping level based on nearby sheep ---
	var herd_center = get_herd_center()
	var group_lvl = blackboard.get_var("grouping_level", 0.0)
	
	var nearby_sheep = 0
	for s in agent.get_tree().get_nodes_in_group("Sheep"):
		if s == agent:
			continue
		if agent.global_position.distance_to(s.global_position) <= influence_radius:
			nearby_sheep += 1

	# Increase grouping if at least one sheep is nearby, decrease if alone
	if nearby_sheep > 0:
		group_lvl = clamp(group_lvl + delta * group_increase_rate, 0.0, 1.0)
	else:
		group_lvl = clamp(group_lvl - delta * group_decrease_rate, 0.0, 1.0)
	blackboard.set_var("grouping_level", group_lvl)
	
	if group_lvl > 0.5:
		return FAILURE
	

	if herd_center != Vector2.ZERO:
		var to_herd = (herd_center - agent.global_position).normalized()
		var herd_strength = agent.herd_strength if "herd_strength" in agent else 0.2
		herd_strength += group_lvl * 0.1  # grouping_level affects herd pull
		dir = (dir * (1.0 - herd_strength) + to_herd * herd_strength).normalized()

	# --- Movement ---
	agent.velocity = dir * agent.wander_speed
	agent.move_and_slide()

	return RUNNING

# --- Helper: Compute herd center ---
func get_herd_center() -> Vector2:
	var sheep_nodes = agent.get_tree().get_nodes_in_group("Sheep")
	if sheep_nodes.size() <= 1:
		return Vector2.ZERO

	var sum = Vector2.ZERO
	var count = 0
	for s in sheep_nodes:
		if s == agent:
			continue
		sum += s.global_position
		count += 1

	if count == 0:
		return Vector2.ZERO
	return sum / count

# --- Helper: Pick a new step ---
func _pick_new_step() -> void:
	if not agent.ground_area:
		return

	var tries = 0
	while tries < 10:
		tries += 1
		var angle = rng.randf_range(0, TAU)
		var step_len = rng.randf_range(agent.step_distance_range.x, agent.step_distance_range.y)
		var offset = Vector2(cos(angle), sin(angle)) * step_len
		var candidate = agent.global_position + offset

		# Clamp inside ground area
		var collision_shape: CollisionShape2D = agent.ground_area.get_node("GroundColShape")
		var extents = collision_shape.shape.extents
		var center = collision_shape.global_position
		var top_left = center - extents
		var bottom_right = center + extents

		candidate.x = clamp(candidate.x, top_left.x, bottom_right.x)
		candidate.y = clamp(candidate.y, top_left.y, bottom_right.y)

		# Avoid forbidden areas
		if not agent.is_in_forbidden_area(candidate):
			target_position = candidate
			if blackboard:
				blackboard.set_var("pos", target_position)
			return

	# fallback: stay still
	target_position = agent.global_position
