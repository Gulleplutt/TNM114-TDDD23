extends BTCondition

func _tick(delta: float) -> Status:
	if not agent.player:
		print("No player assigned")
		return FAILURE

	var to_player = agent.player.global_position - agent.global_position
	print("Distance to player:", to_player.length())
	
	if to_player.length() < agent.flee_distance:
		print("Flee condition SUCCESS")
		return SUCCESS
	else:
		return FAILURE
