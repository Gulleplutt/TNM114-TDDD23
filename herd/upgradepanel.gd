extends Panel

signal upgrade_selected(upgrade: String)

func _ready():
	# Connect buttons to emit the upgrade type
	$VBoxContainer/SpeedButton.pressed.connect(func():
		emit_signal("upgrade_selected", "speed")
		visible = false
	)

	$VBoxContainer/BarkButton.pressed.connect(func():
		emit_signal("upgrade_selected", "bark")
		visible = false
	)

	visible = false
