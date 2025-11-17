extends BTAction

var freeze_time := 0.0

func _enter() -> void:
	freeze_time = 2.0  # Freeze for 2 seconds
	agent.velocity = Vector2.ZERO  # Stop movement

func _tick(delta: float) -> Status:
	freeze_time -= delta
	agent.velocity = Vector2.ZERO
	if freeze_time <= 0.0:
		return SUCCESS
	return RUNNING
