extends ParallaxBackground


func advance(delta: float, speed: float) -> void:
	scroll_offset.x -= delta * speed
