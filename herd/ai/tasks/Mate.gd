extends BTAction

@export var reproduction_distance: float = 100.0
@export var reproduction_time: float = 3.0
@export var reproduction_cooldown: float = 10.0

var partner = null
var timer: float = 0.0
var cooldown: float = 0.0
var rng = RandomNumberGenerator.new()

func _enter() -> void:
	rng.randomize()
	timer = 0.0
	partner = null

func _tick(delta: float) -> Status:
	if not agent or not blackboard:
		return FAILURE

	var grouping = blackboard.get_var("grouping_level")
	if grouping < 0.5:
		print(grouping)
		return FAILURE
	# Apply cooldown
	if cooldown > 0:
		cooldown -= delta
		blackboard.set_var("can_mate", false)
		return FAILURE
	else:
		blackboard.set_var("can_mate", true)

	# Abort if in danger
	var to_player = agent.player.global_position - agent.global_position
	var barked = blackboard.get_var("bark_alerted", false)
	if to_player.length() < agent.flee_distance or barked:
		return FAILURE

	# Lost partner
	if partner and (not is_instance_valid(partner) or agent.global_position.distance_to(partner.global_position) > reproduction_distance * 2):
		partner = null
		timer = 0.0
		return FAILURE

	# Find a partner if needed
	if partner == null:
		partner = _find_partner()
		if partner == null:
			return FAILURE

	# Approach partner
	var dist = agent.global_position.distance_to(partner.global_position)
	if dist > reproduction_distance:
		var dir = (partner.global_position - agent.global_position).normalized()
		agent.velocity = dir * agent.wander_speed * 0.5
		agent.move_and_slide()
		timer = max(timer - delta, 0.0)
		return RUNNING
	
	# Close enough — bond and spawn child
	timer += delta
	timer += delta * blackboard.get_var("grouping_level", 0.0) * 0.5
	if timer >= reproduction_time:
		
		_spawn_child(partner)
		timer = 0.0
		cooldown = reproduction_cooldown
		partner = null
		return SUCCESS

	return RUNNING

func _find_partner():
	var sheep_list = agent.get_tree().get_nodes_in_group("Sheep")
	
	for s in sheep_list:
		if s == agent:
			continue
		if not s.blackboard:
			continue
		if not s.blackboard.get_var("can_mate", true):
			continue
		var dist = agent.global_position.distance_to(s.global_position)
		
		if dist < reproduction_distance:
			#var avg_group = (blackboard.get_var("grouping_level", 0.0) + s.blackboard.get_var("grouping_level", 0.0)) / 2.0
			#if avg_group > 0.0:
			return s
	return null

func _spawn_child(other):
	print("we fuckin")
	
	var new_sheep = GameManager.sheep_scene.instantiate() as Sheep
	if not new_sheep:
		push_error("Spawned node is not a Sheep!")
		return
	
	# Add first
	var parent_node = agent.get_parent()
	if not parent_node:
		parent_node = agent.get_tree().current_scene
	parent_node.add_child(new_sheep)

	# Then set global position
	new_sheep.global_position = (agent.global_position + other.global_position) / 2.0
	new_sheep.player = GameManager.player_node

	print("Spawning new sheep at", new_sheep.global_position)

	GameManager.assign_name_and_load_stats(new_sheep)
	GameManager.sheep_in_scene += 1

	# Cooldowns
	agent.can_mate = false
	if agent.blackboard:
		agent.blackboard.set_var("can_mate", false)
		agent.blackboard.set_var("grouping_level", 0.0)

	if other:
		other.can_mate = false
		if other.blackboard:
			other.blackboard.set_var("can_mate", false)
			other.blackboard.set_var("grouping_level", 0.0)
