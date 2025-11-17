extends BTAction

@export var base_hay_radius: float = 200.0
@export var max_hay_radius: float = 350.0
@export var eat_distance: float = 40.0
@export var base_speed_factor: float = 0.9
@export var hungry_speed_boost: float = 1.5

var eating: bool = false

func _enter() -> void:
	eating = false

func _tick(delta: float) -> Status:
	if not blackboard:
		return FAILURE

	if blackboard.get_var("bark_alerted", false):
		return FAILURE

	var hay_pos = blackboard.get_var("hay_position", null)
	var hay_dist = blackboard.get_var("hay_distance", INF)
	var hunger = clamp(blackboard.get_var("hunger_level", 0.0), 0.0, 1.0)

	if not hay_pos:
		return FAILURE

	# Dynamic radius
	var effective_radius = lerp(base_hay_radius, max_hay_radius, hunger)
	if hay_dist > effective_radius:
		return FAILURE

	# Eating logic
	if hay_dist < eat_distance:
		agent.velocity = Vector2.ZERO

		if not eating:
			eating = true
			agent.is_eating = true
			print(agent.name, "started eating hay.")

		# Don't modify hunger here!
		return RUNNING

	# If sheep moved away from hay
	if eating:
		eating = false
		agent.is_eating = false
		print(agent.name, "stopped eating (moved away).")

	# Move toward hay
	var speed_factor = lerp(base_speed_factor, hungry_speed_boost, hunger)
	var dir = (hay_pos - agent.global_position).normalized()
	agent.velocity = dir * (agent.wander_speed * speed_factor)
	agent.move_and_slide()

	return RUNNING
