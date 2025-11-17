extends BTAction

@export var commit_distance: float = 100.0
@export var approach_speed: float = 120.0

var committed: bool = false

func _enter() -> void:
	committed = false

func _tick(delta: float) -> Status:
	if not blackboard:
		return FAILURE

	var barn_pos = blackboard.get_var("barn_position", null)
	if not barn_pos:
		print("hej")
		return FAILURE

	var to_barn = barn_pos - agent.global_position
	var dist = to_barn.length()

	# Only act when close enough
	if dist > commit_distance:
		return FAILURE

	if not committed:
		committed = true
		print(agent.name, "running into barn!")

		# Temporarily ignore other sheep/fences, but keep barn detection
		# Assuming barns are on layer 2
		agent.collision_layer = 1
		agent.collision_mask = 1 << 1  # only detect layer 2 (the barn)



	# Move straight toward barn
	agent.velocity = to_barn.normalized() * approach_speed
	agent.move_and_slide()

	# **Do NOT stop the sheep manually**
	# Let the Barn Area2D detect entry
	return RUNNING
