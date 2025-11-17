extends Control

@onready var play_button = $CenterContainer/VBoxContainer/PlayGame
@onready var music = $Music

func _ready():
	play_button.pressed.connect(_on_play_pressed)
	music.play()

func _on_play_pressed():
	# Load the main game scene
	var main_scene = load("res://Scenes/main.tscn") as PackedScene
	if main_scene:
		get_tree().change_scene_to_packed(main_scene)
	else:
		push_error("Failed to load main.tscn")
