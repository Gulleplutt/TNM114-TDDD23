# FleeCondition.gd
extends BTCondition

func _tick(delta: float) -> Status:
	if not agent.player or not blackboard:
		return FAILURE

	var to_player = agent.player.global_position - agent.global_position
	var barked = blackboard.get_var("bark_alerted", false)
	

	if barked or to_player.length() < agent.flee_distance:
		agent.set_fleeing(true)
		return SUCCESS
	else:
		agent.set_fleeing(false)
	return FAILURE
