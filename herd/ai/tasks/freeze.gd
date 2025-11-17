extends BTCondition

@export var threshold: float = 1.0

func _check() -> bool:
	if not agent.blackboard:
		return false
	var fear = agent.blackboard.get_var("fear_level", 0.0)
	return fear >= threshold
