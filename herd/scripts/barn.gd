extends Area2D
@onready var sprite = $AnimatedSprite2D

func _on_body_entered(body: Node2D) -> void:
	if body is Sheep:
		if not body.has_entered_barn:
			print("Sheep entered barn!")
			sprite.play("enter")
			body.has_entered_barn = true
			GameManager.sheep_entered_barn(body)
			body.velocity = Vector2.ZERO
			body.visible = false
			
