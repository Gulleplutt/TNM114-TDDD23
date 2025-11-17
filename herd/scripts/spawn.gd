extends Node2D

@export var sheep_scene: PackedScene
@export var dog_node: CharacterBody2D
@export var spawn_area: Vector2 = Vector2(300, 200)
@export var spawn_origin: Vector2 = Vector2(50, 50)
@export var sheep_per_wave: int = 10
@export var show_spawn_area: bool = false

func _ready():
	add_to_group("Spawner")
	if not sheep_scene or not dog_node:
		push_error("Spawner not set up properly")
		return
	spawn_wave(sheep_per_wave)
	GameManager.rounds_survived = 0
	GameManager.start_round_timer()
	GameManager.all_sheep_gone.connect(_on_all_sheep_gone)

func spawn_wave(amount: int) -> void:
	var sheep_list = get_tree().get_nodes_in_group("Sheep")
	var water_areas = get_tree().get_nodes_in_group("Water")
	
	for i in range(amount):
		var sheep: Sheep
		var spawn_pos: Vector2 = Vector2.ZERO
		
		# Try multiple times to find a valid spawn position
		var tries = 0
		while tries < 30:
			tries += 1
			var candidate = spawn_origin + Vector2(randf() * spawn_area.x, randf() * spawn_area.y)
			var valid = true

			# Check if this candidate point overlaps with any water area
			for water in water_areas:
				if not (water is Area2D):
					continue
				for child in water.get_children():
					if child is CollisionShape2D:
						var shape = child.shape
						if shape is RectangleShape2D:
							var rect = Rect2(water.global_position - shape.extents, shape.extents * 2.0)
							if rect.has_point(candidate):
								valid = false
								break
						elif shape is CircleShape2D:
							if candidate.distance_to(water.global_position) < shape.radius:
								valid = false
								break
				if not valid:
					break

			if valid:
				spawn_pos = candidate
				break
		
		if spawn_pos == Vector2.ZERO:
			print("⚠️ Could not find valid spawn position outside water after 30 tries!")
			continue

		# Create or reuse sheep
		if i < sheep_list.size():
			sheep = sheep_list[i]
			sheep.position = spawn_pos
			sheep.has_entered_barn = false
			sheep.velocity = Vector2.ZERO
			sheep.visible = true
		else:
			sheep = sheep_scene.instantiate() as Sheep
			sheep.position = spawn_pos
			sheep.player = dog_node
			add_child(sheep)
			GameManager.assign_name_and_load_stats(sheep)

		GameManager.sheep_in_scene += 1


func _on_all_sheep_gone() -> void:
	GameManager.stop_round_timer()
	spawn_wave(sheep_per_wave)
	GameManager.rounds_survived += 1
	GameManager.start_round_timer()

func _draw():
	if show_spawn_area:
		draw_rect(Rect2(spawn_origin, spawn_area), Color(0, 1, 0, 0.3), true)
		draw_rect(Rect2(spawn_origin, spawn_area), Color(0, 1, 0, 1), false)
