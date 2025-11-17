extends BTCondition

func _tick(delta: float) -> Status:
	if not blackboard:
		return FAILURE

	if blackboard.has_var("bark_alerted") and blackboard.get_var("bark_alerted") == true:
		print("BarkCondition SUCCESS for", agent.name)
		return SUCCESS
	return FAILURE
