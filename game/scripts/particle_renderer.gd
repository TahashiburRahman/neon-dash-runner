extends Node2D

const SPARK_TEXTURE := preload("res://assets/Sprites/Tiles/Default/star.png")

func burst(origin: Vector2, particle_count: int, tint: Color) -> void:
	var effect := CPUParticles2D.new()
	effect.texture = SPARK_TEXTURE
	effect.amount = particle_count
	effect.lifetime = 0.48
	effect.one_shot = true
	effect.explosiveness = 0.9
	effect.direction = Vector2(0.0, -1.0)
	effect.spread = 180.0
	effect.gravity = Vector2(0.0, 130.0)
	effect.initial_velocity_min = 60.0
	effect.initial_velocity_max = 190.0
	effect.scale_amount_min = 0.16
	effect.scale_amount_max = 0.32
	effect.color = tint
	effect.position = origin
	add_child(effect)
	effect.emitting = true
	get_tree().create_timer(1.0, true).timeout.connect(effect.queue_free)
