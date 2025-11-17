extends Panel

@onready var name_label = $HBoxContainer/VBoxContainer/NameLabel
@onready var stats_label = $HBoxContainer/VBoxContainer/StatsLabel
@onready var message_label = $HBoxContainer/VBoxContainer/MessageLabel
@onready var sprite = $HBoxContainer/Panel/Sprite

func _ready():
	GameManager.funny_message_ready.connect(_on_funny_message_ready)
	sprite.play("default")
	
# Show stats from a sheep
func show_sheep_stats(sheep):
	if not sheep or not sheep.blackboard:
		return

	var fear = sheep.blackboard.get_var("fear_level", 0.0)
	var hunger = sheep.blackboard.get_var("hunger_level", 0.0)
	var group = sheep.blackboard.get_var("grouping_level", 0.0)

	#  use sheep.sheep_name instead of node.name
	name_label.text = "Sheep: %s" % sheep.sheep_name
	stats_label.text = "Fear: %.2f\nHunger: %.2f\nGrouping: %.2f" % [
		fear, hunger, group
	]
	#message_label.text = msg
	var stats_dict = {
		"fear": fear,
		"hunger": hunger,
		"grouping": group,
		"name": sheep.sheep_name
	}
	visible = true


# Hide panel
func hide_stats():
	visible = false

func _on_funny_message_ready(msg: String):
	message_label.text = msg
