extends Node

var score: int = 0
var sheep_in_scene: int = 0
@export var sheep_scene: PackedScene = preload("res://Scenes/agents/sheep.tscn")


signal all_sheep_gone
signal funny_message_ready(msg: String)

var box_container
var stats_panel
var upgrade_panel
var player_node
var dog_sprite
var bark_sound: AudioStreamPlayer2D
var round_timer_label
var game_over_label
var play_again_button
var tjalfredLabel
var space_sprite
var C_sprite
var roundLabel
var game_over_base_scale: Vector2
var event_label
var music

var http_request: HTTPRequest
var api_key: String = ""  # not needed for Ollama, but left here for compatibility

# List of names to assign
var sheep_names: Array = ["Shaun", "Sean", "Shawn", "Shaunne", "Shaan", "Shon", "Shaughn", "Milo", "Shane", "Simon"]
var name_index: int = 0

var picked_sheep = false



# Ollama endpoint
var ollama_url: String = "http://localhost:11434/v1/chat/completions"

var sheep_stats: Dictionary = {}

#@onready var round_timer_label = get_node("/root/MainScene/CanvasLayer/Timer")

var round_timer: Timer
var round_time: float = 70.0 
var remaining_time: float = 0.0
var rounds_survived: int = 0

var barkLevel : int = 1
var speedLevel : int = 1



func _ready():
	rounds_survived = 0
	http_request = HTTPRequest.new()
	add_child(http_request)
	http_request.request_completed.connect(_on_http_request_completed)
	
	# Check which scene is loaded
	var current_scene = get_tree().current_scene
	if current_scene.name == "MainScene":
		_setup_after_main_scene_loaded()
	else:
		# Wait for scene change to MainScene
		get_tree().connect("node_added", Callable(self, "_on_node_added"))



func _on_node_added(node):
	if node.name == "MainScene":
		get_tree().disconnect("node_added", Callable(self, "_on_node_added"))
		call_deferred("_setup_after_main_scene_loaded")

func _setup_after_main_scene_loaded():
	_fetch_main_scene_nodes()
	_setup_ui()
	_setup_timers()
	if not sheep_scene:
		sheep_scene = preload("res://Sheep.tscn") 
	start_round_timer()
	music.play()
	

func _fetch_main_scene_nodes():
	var main_scene = get_tree().current_scene
	if not main_scene:
		push_error("MainScene not found!")
		return
	
	box_container = main_scene.get_node("Ui/UILayer/Panel/MC/HBoxContainer")
	stats_panel = main_scene.get_node("CanvasLayer/SheepStatsPanel")
	upgrade_panel = main_scene.get_node("CanvasLayer/UpgradePanel")
	player_node = main_scene.get_node("dog")
	dog_sprite = box_container.get_node("Box4/HBoxContainer/Panel/DogSprite")
	bark_sound = main_scene.get_node("dog/Bark")
	round_timer_label = box_container.get_node("Box2/MarginContainer/VBoxContainer/Timer")
	game_over_label = main_scene.get_node("CanvasLayer/VBoxContainer/GameOver")
	play_again_button = main_scene.get_node("CanvasLayer/VBoxContainer/PlayAgain")
	tjalfredLabel = box_container.get_node("Box4/HBoxContainer/VBoxContainer/TjalfredStats")
	space_sprite = box_container.get_node("Box3/MarginContainer/VBoxContainer2/HBoxContainer2/Space")
	C_sprite = box_container.get_node("Box3/MarginContainer/VBoxContainer2/HBoxContainer/C")
	roundLabel = box_container.get_node("Box2/MarginContainer/VBoxContainer/RoundLabel")
	event_label = main_scene.get_node("CanvasLayer/EventLabel")
	music = main_scene.get_node("Music")

	# Connect signals
	dog_sprite.frame_changed.connect(_on_dog_frame_changed)
	if play_again_button:
		play_again_button.pressed.connect(_on_play_again_pressed)
	if upgrade_panel:
		upgrade_panel.upgrade_selected.connect(_on_upgrade_selected)

	_reloadUI()

func _setup_timers():
	# Round timer
	round_timer = Timer.new()
	round_timer.one_shot = false
	round_timer.wait_time = 1.0
	round_timer.timeout.connect(_on_round_timer_tick)
	add_child(round_timer)

	# Pick timer
	var pick_timer = Timer.new()
	pick_timer.wait_time = 20.0
	pick_timer.one_shot = false
	pick_timer.autostart = true
	pick_timer.timeout.connect(_on_pick_timer_timeout)
	add_child(pick_timer)


func _setup_ui():
	# Make sure nodes exist
	if not stats_panel or not play_again_button or not dog_sprite or not upgrade_panel:
		push_error("UI nodes not ready yet")
		return

	# Get viewport size
	var VPsize = get_viewport().get_visible_rect().size

	# Stats panel positioning
	var stats_corners = [
		Vector2(200, 0.8 * VPsize.y + 40),
		Vector2(0,0),
		Vector2(0,0),
		Vector2(600, VPsize.y - 10)
	]
	stats_panel.position = stats_corners[0]
	stats_panel.size = stats_corners[3] - stats_corners[0]
	stats_panel.visible = false

	# Connect signals safely
	play_again_button.pressed.connect(_on_play_again_pressed)
	dog_sprite.frame_changed.connect(_on_dog_frame_changed)
	upgrade_panel.upgrade_selected.connect(_on_upgrade_selected)

	# Assign names to all sheep after nodes are ready
	call_deferred("_assign_names_to_all_sheep")

	# Reload UI text
	_reloadUI()

	# Connect when all sheep are gone
	connect("all_sheep_gone", Callable(self, "_show_upgrade_panel"))

func _process(delta):
	# Only run if nodes are loaded
	if not player_node or not C_sprite or not space_sprite:
		return

	# Dog boost UI
	if player_node.boosting:
		C_sprite.frame = 1
		C_sprite.modulate.a = 0.5
	else:
		C_sprite.frame = 0
		C_sprite.modulate.a = 1.0

	# Dog bark UI
	if player_node.barking:
		space_sprite.frame = 1
		space_sprite.modulate.a = 0.5
	else:
		space_sprite.frame = 0
		space_sprite.modulate.a = 1.0



func _reloadUI():
	tjalfredLabel.text = "Speed: " + str(speedLevel) + "\n" + "Bark: " + str(barkLevel)
	roundLabel.text = "ROUND " + str(rounds_survived + 1)

func _on_pick_timer_timeout():
	if not picked_sheep:
		pick_random_sheep()
	else:
		# Reset the flag to allow next selection after current one is done
		picked_sheep = false

func pick_random_sheep() -> void:
	var sheep_list = get_tree().get_nodes_in_group("Sheep")
	if sheep_list.is_empty():
		return
	
	# Pick a random sheep
	var random_sheep = sheep_list[randi() % sheep_list.size()]
	picked_sheep = true
	
	# Gather its stats
	var stats_dict = {
		"fear": random_sheep.fear_level,
		"hunger": random_sheep.hunger_level,
		"grouping": random_sheep.grouping_level,
		"name": random_sheep.sheep_name
	}
	
	print("Randomly picked sheep: ", random_sheep.sheep_name)
	
	# Send to Ollama for a quote
	request_funny_message(stats_dict, random_sheep.sheep_name)


func _check_or_start_ollama():
	var test_req := HTTPRequest.new()
	add_child(test_req)
	test_req.request_completed.connect(func(result, response_code, headers, body):
		print("RESPONSE CODE RECEIVED")
		if response_code == 200:
			print("Ollama is running.")
		else:
			print("⚠️ Ollama not responding, trying to start...")
			OS.execute("ollama", ["serve"])
		test_req.queue_free()
	)
	# Ollama has /api/tags endpoint that lists available models
	test_req.request("http://localhost:11434/api/tags")


func request_funny_message(sheep_stats: Dictionary, sheep_name: String):
	var url = "http://127.0.0.1:5000/sheepquote"
	var headers = ["Content-Type: application/json"]
	var body = {"sheep_stats": sheep_stats}

	# create a new HTTPRequest node
	var req = HTTPRequest.new()
	add_child(req)

	# store which sheep made this request
	req.set_meta("sheep_name", sheep_name)

	req.request_completed.connect(func(result, response_code, headers, body):
		_on_http_request_completed(result, response_code, headers, body, req))
	req.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	print("Sending request for sheep:", sheep_name)


func _on_http_request_completed(result, response_code, headers, body, req: HTTPRequest):
	var sheep_name = req.get_meta("sheep_name") if req.has_meta("sheep_name") else "A sheep"
	req.queue_free()

	var text = body.get_string_from_utf8()
	print("Response from", sheep_name, ":", text)

	if response_code == 200:
		var data = JSON.parse_string(text)
		if data and data.has("quote"):
			emit_signal("funny_message_ready", data["quote"])
			_show_dots(sheep_name)
		else:
			emit_signal("funny_message_ready", "%s tried to speak, but nothing came out..." % sheep_name)
	else:
		emit_signal("funny_message_ready", "%s mumbled something unintelligible (server error)" % sheep_name)

func _show_dots(sheep_name: String):
	for sheep in get_tree().get_nodes_in_group("Sheep"):
		if sheep.sheep_name == sheep_name:
			if sheep.has_node("DotsButton"):
				var btn = sheep.get_node("DotsButton")
				btn.visible = true
				# Optional: hide after 5 seconds
				await get_tree().create_timer(15.0).timeout
				btn.visible = false
			break

# GameManager.gd
func assign_name_and_load_stats(sheep: Sheep) -> void:
	if not sheep.sheep_name or sheep.sheep_name == "Unnamed Sheep":
		if name_index < sheep_names.size():
			sheep.sheep_name = sheep_names[name_index]
		else:
			sheep.sheep_name = "Sheep_%d" % name_index
		name_index += 1
	# Load stats
	load_sheep_stats(sheep)


func _input(event):
	# Only handle input if the MainScene is active and camera exists
	if get_tree().current_scene.name != "MainScene":
		return
	
	var cam = get_viewport().get_camera_2d()
	if not cam:
		return  # Camera not ready yet

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_pos = cam.get_global_mouse_position() 
		var space_state = get_viewport().get_world_2d().direct_space_state

		var query = PhysicsPointQueryParameters2D.new()
		query.position = mouse_pos
		query.collide_with_areas = true
		query.collide_with_bodies = true

		var result = space_state.intersect_point(query, 32)

		var clicked_sheep = false

		for hit in result:
			var clicked_node = hit["collider"]
			if clicked_node.is_in_group("Sheep"):
				stats_panel.show_sheep_stats(clicked_node)
				clicked_sheep = true
				break
			elif clicked_node == player_node:
				dog_sprite.play("bark")

		if not clicked_sheep:
			stats_panel.hide_stats()



func _assign_name(sheep):
	if sheep is Sheep:
		var barn_node = get_node("/root/MainScene/BarnContainer/Barn")
		if barn_node:
			sheep.blackboard.set_var("barn_position", barn_node.global_position)
		if name_index < sheep_names.size():
			sheep.sheep_name = sheep_names[name_index]
		else:
			sheep.sheep_name = "Sheep_%d" % name_index
		#print("✅ Named sheep:", sheep.sheep_name)
		name_index += 1
	else:
		print("❌ This node is not a Sheep:", sheep)

func sheep_entered_barn(sheep: Sheep) -> void:
	save_sheep_stats(sheep)   # Save before removing
	score += 1
	remaining_time +=5
	event_label.self_modulate = Color("#20ea20")
	event_label.text = "+5 sec"
	event_label.visible = true
	_sheep_removed()
	
	await get_tree().create_timer(2.0).timeout
	event_label.visible = false

func sheep_escaped(sheep: Sheep) -> void:
	save_sheep_stats(sheep)   # Save before removing
	_sheep_removed()

func _sheep_removed() -> void:
	sheep_in_scene -= 1
	stats_panel.hide_stats()
	
	if sheep_in_scene <= 0:
		_show_upgrade_panel()
		

func save_sheep_stats(sheep: Sheep) -> void:
	if not sheep: 
		return
	sheep_stats[sheep.sheep_name] = {
		"fear_level": sheep.fear_level,
		"hunger_level": sheep.hunger_level,
		"grouping_level": sheep.grouping_level
	}
	
func sheep_drowned(sheep: Sheep) -> void:
	save_sheep_stats(sheep)  
	remaining_time -= 5
	event_label.self_modulate = Color("#ea2020")
	event_label.text = "Sheep drowned: -5 sec"
	event_label.visible = true
	_sheep_removed()
	
	await get_tree().create_timer(2.0).timeout
	event_label.visible = false


func load_sheep_stats(sheep: Sheep) -> void:
	if sheep and sheep.sheep_name in sheep_stats:
		var stats = sheep_stats[sheep.sheep_name]
		sheep.fear_level = stats["fear_level"]
		sheep.hunger_level = stats["hunger_level"]
		sheep.grouping_level = stats["grouping_level"]
		print("📂 Loaded stats for", sheep.sheep_name, stats)

func rebalance_sheep_stats():
	if sheep_stats.size() == 0:
		return

	var fear_sum = 0.0
	var hunger_sum = 0.0
	var group_sum = 0.0

	for s in sheep_stats.values():
		fear_sum += s["fear_level"]
		hunger_sum += s["hunger_level"]
		group_sum += s["grouping_level"]

	var avg_fear = fear_sum / sheep_stats.size()
	var avg_hunger = hunger_sum / sheep_stats.size()
	var avg_group = group_sum / sheep_stats.size()
	var normalize_strength = 0.3

	for sheep_name in sheep_stats.keys():
		var s = sheep_stats[sheep_name]

		s["fear_level"] = lerp(s["fear_level"], 0.4, 0.4)
		s["fear_level"] = lerp(s["fear_level"], avg_fear, normalize_strength)
		s["fear_level"] = clamp(s["fear_level"] + randf_range(-0.05, 0.05), 0.0, 1.0)

		
		s["hunger_level"] = lerp(s["hunger_level"], avg_hunger, normalize_strength * 0.5)
		s["hunger_level"] = clamp(s["hunger_level"] + randf_range(0.05, 0.15), 0.0, 1.0)

		s["grouping_level"] = lerp(s["grouping_level"], avg_group, normalize_strength * 0.2)
		s["grouping_level"] = clamp(s["grouping_level"] + randf_range(-0.02, 0.02), 0.0, 1.0)

	print("🌾 Rebalanced sheep stats between waves:")
	print("  Avg Fear: %.2f | Hunger: %.2f | Grouping: %.2f" % [avg_fear, avg_hunger, avg_group])


func _show_upgrade_panel():
	
	upgrade_panel.visible = true
	
func _on_dog_frame_changed():
	if dog_sprite.animation == "bark" and dog_sprite.frame == 4:
		bark_sound.play()

func _on_upgrade_selected(upgrade: String):
	match upgrade:
		"speed":
			player_node.upgrade_speed()
			speedLevel += 1
		"bark":
			player_node.upgrade_bark_area()
			barkLevel += 1
	_reloadUI()
	dog_sprite.play("bark")
	
	print("✅ Upgrade selected:", upgrade)
	upgrade_panel.visible = false

	
	rebalance_sheep_stats()

	# kort timer nu? venne
	#await get_tree().create_timer(1.0).timeout
	emit_signal("all_sheep_gone")  


func start_round_timer():
	
	remaining_time = round_time
	update_timer_label()
	if round_timer:
		round_timer.start()

func stop_round_timer():
	round_timer.stop()

func _on_round_timer_tick():
	remaining_time -= 1.0
	if remaining_time <= 0:
		remaining_time = 0
		stop_round_timer()
		_on_round_timer_expired()
		#emit_signal("all_sheep_gone") # End round if time runs out
	update_timer_label()

func update_timer_label():
	if not is_instance_valid(round_timer_label):
		return
	if remaining_time <= 10:
		round_timer_label.self_modulate = Color("#ea2020")
	else:
		round_timer_label.self_modulate = Color("#fff61a")
	round_timer_label.text = "%d s" % int(remaining_time)

func _on_round_timer_expired():
	stop_round_timer()

	# Reset sheep stats but keep them saved for the next session
	for sheep_name in sheep_stats.keys():
		
		sheep_stats[sheep_name] = {
			"fear_level": 0.0,
			"hunger_level": 0.0,
			"grouping_level": 0.0
		}

	# Hide UI
	stats_panel.visible = false
	upgrade_panel.visible = false
	

	# Show Game Over + Play Again
	if game_over_label:
		game_over_label.text = "GAME OVER\nYou managed %d rounds!" % rounds_survived
		game_over_label.visible = true
		game_over_base_scale = Vector2(2, 2)  # scale up without changing font
		game_over_label.scale = game_over_base_scale

	if play_again_button:
		play_again_button.visible = true
		play_again_button.disabled = false

	# Optional: stop sheep
	for sheep in get_tree().get_nodes_in_group("Sheep"):
		if sheep.has_method("stop_moving"):
			sheep.stop_moving()

func _on_play_again_pressed():
	play_again_button.disabled = true
	restart_game()


func restart_game():
	# Reset all important stats
	score = 0
	#sheep_in_scene = 0
	sheep_stats.clear()
	name_index = 0
	rounds_survived = 0
	barkLevel = 1
	speedLevel = 1
	remaining_time = round_time
	start_round_timer()
	
	# Hide UI
	if game_over_label:
		game_over_label.visible = false
	if play_again_button:
		play_again_button.visible = false

	# Reload the current main scene completely
	var main_scene = load("res://MainScene.tscn")  # change to your main scene path if needed
	get_tree().change_scene_to_packed(main_scene)
