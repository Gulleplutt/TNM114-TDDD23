extends BTAction

var flee_timer: float = 0.0

func _enter() -> void:
	flee_timer = agent.rng.randf_range(agent.flee_cooldown_range.x, agent.flee_cooldown_range.y)

func _tick(delta: float) -> Status:
	if not agent.player:
		return FAILURE

	var to_player = agent.player.global_position - agent.global_position
	var flee_dir = -to_player.normalized()
	agent.velocity = flee_dir * agent.flee_speed
	agent.move_and_slide()

	flee_timer -= delta
	return SUCCESS if flee_timer <= 0 else RUNNING
