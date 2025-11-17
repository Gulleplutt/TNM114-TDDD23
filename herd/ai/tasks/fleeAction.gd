extends BTAction

var flee_time: float = 0.0
var slow_down_time: float = 0.8
var state: String = "flee"  # "flee", "slow", "done"

func _enter() -> void:
	flee_time = agent.rng.randf_range(agent.flee_cooldown_range.x, agent.flee_cooldown_range.y)
	state = "flee"

	if blackboard and blackboard.has_var("bark_alerted"):
		blackboard.set_var("bark_alerted", false)

	if blackboard:
		var fear = blackboard.get_var("fear_level", 0.5)
		fear = clamp(fear + 0.1, 0.0, 1.0)
		blackboard.set_var("fear_level", fear)
		print("Sheep fleeing! Fear level:", fear, "->", get_fear_state(fear))


func _tick(delta: float) -> Status:
	if not agent.player:
		return FAILURE

	var to_player = agent.player.global_position - agent.global_position
	var fear = blackboard.get_var("fear_level", 0.5)
	var fear_state = get_fear_state(fear)

	var hay_pos: Vector2 = blackboard.get_var("hay_position", Vector2.ZERO)
	var hay_distance: float = blackboard.get_var("hay_distance", INF)

	# Dynamic flee parameters
	var dynamic_flee_distance = agent.flee_distance * (1.0 + fear)
	var flee_speed = agent.flee_speed

	match fear_state:
		"calm":
			dynamic_flee_distance *= 0.9
			flee_speed *= 0.9
		"nervous":
			dynamic_flee_distance *= 1.2
		"panicked":
			dynamic_flee_distance *= 2.0
			flee_speed *= 1.3

	match state:
		"flee":
			flee_time -= delta

			# ⚖️ Small hesitation near hay, but never fully anchors them
			if hay_distance < 200.0:
				flee_speed *= 0.9  # only slightly slower near hay
				dynamic_flee_distance *= 0.95

			if flee_time <= 0 and to_player.length() > dynamic_flee_distance:
				state = "slow"
				flee_time = slow_down_time + agent.rng.randf_range(-0.3, 0.5)

			_do_move(delta, flee_speed, hay_pos, hay_distance, to_player)
			return RUNNING

		"slow":
			flee_time -= delta
			var t = 1.0 - clamp(flee_time / slow_down_time, 0.0, 1.0)
			var current_speed = lerp(flee_speed, agent.wander_speed, t)
			_do_move(delta, current_speed, hay_pos, hay_distance, to_player)

			if flee_time <= 0:
				state = "done"
			return RUNNING

		"done":
			agent.velocity = Vector2.ZERO
			return SUCCESS

	return RUNNING


func _do_move(delta: float, speed: float, hay_pos: Vector2, hay_distance: float, to_player: Vector2) -> void:
	var flee_dir = -to_player.normalized()

	if to_player.length() > agent.flee_distance * 1.2 and hay_distance < 400.0:
		var to_hay = (hay_pos - agent.global_position).normalized()
		flee_dir = (flee_dir * 0.85 + to_hay * 0.15).normalized()  

	# Flocking (unchanged)
	var neighbors = []
	for other in agent.get_tree().get_nodes_in_group("Sheep"):
		if other != agent:
			var dist = agent.global_position.distance_to(other.global_position)
			if dist < 180.0:
				neighbors.append({"pos": other.global_position, "dist": dist})

	if neighbors.size() > 0:
		var avg_pos = Vector2.ZERO
		var sep_force = Vector2.ZERO

		for n in neighbors:
			avg_pos += n["pos"]
			if n["dist"] < 30.0:
				sep_force += (agent.global_position - n["pos"]).normalized() / max(n["dist"], 1.0)
		avg_pos /= neighbors.size()

		var to_center = (avg_pos - agent.global_position).normalized()
		if sep_force != Vector2.ZERO:
			sep_force = sep_force.normalized()

		flee_dir = (
			flee_dir * 0.6 +
			to_center * agent.herd_strength +
			sep_force * 0.4
		).normalized()

	# Avoid forbidden areas
	var step = agent.global_position + flee_dir * speed * delta
	if agent.is_in_forbidden_area(step):
		for i in range(-90, 91, 30):
			var rotated = flee_dir.rotated(deg_to_rad(i))
			var candidate = agent.global_position + rotated * speed * delta
			if not agent.is_in_forbidden_area(candidate):
				flee_dir = rotated
				break
	
	agent.velocity = flee_dir * speed
	agent.move_and_slide()


func get_fear_state(fear: float) -> String:
	if fear < 0.33:
		return "calm"
	elif fear < 0.66:
		return "nervous"
	else:
		return "panicked"
