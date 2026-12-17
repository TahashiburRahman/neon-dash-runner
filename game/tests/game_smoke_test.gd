extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	_check(game.get("state") == 0, "main menu is the initial state")

	game.call("_start_new_run")
	game.set("obstacle_timer", 1000.0)
	game.set("coin_timer", 1000.0)
	game.set("powerup_timer", 1000.0)
	await physics_frame
	await physics_frame
	_check(game.get("state") == 1, "start button enters gameplay")

	var player := game.get("player") as CharacterBody2D
	var obstacle_pool: Array = game.get("obstacle_pool")
	var bee_obstacle: Area2D = obstacle_pool[0]
	bee_obstacle.call("activate", 4, player.global_position.x + 200.0, 610.0)
	var bee_sprite := bee_obstacle.get("sprite") as Sprite2D
	var bee_shape := bee_obstacle.get("hit_shape") as CollisionShape2D
	bee_obstacle.call("_process", 0.2)
	_check(
		bee_sprite.texture == load("res://assets/Sprites/Enemies/Default/bee_a.png")
		or bee_sprite.texture == load("res://assets/Sprites/Enemies/Default/bee_b.png"),
		"bee hazard animates with pack frames"
	)
	_check(
		bee_shape.position.y + (bee_shape.shape as RectangleShape2D).size.y * 0.5 < -38.0,
		"bee hitbox clears the runner's slide hitbox"
	)
	game.call("_bot_avoid_obstacles")
	_check(player.get("bot_slide"), "bot slides under the flying bee")
	bee_obstacle.call("deactivate")
	player.call("bot_set_slide", false)

	var sprite := player.get("sprite") as AnimatedSprite2D
	for animation in ["run", "jump", "fall", "slide", "hurt", "death"]:
		_check(sprite.sprite_frames.has_animation(animation), "runner has %s animation" % animation)
	_send_key(KEY_SPACE, true)
	await process_frame
	await physics_frame
	await process_frame
	_check(player.velocity.y < 0.0 and player.get("jumps_used") == 1, "first jump launches")
	_send_key(KEY_SPACE, false)
	await process_frame
	await physics_frame
	_send_key(KEY_SPACE, true)
	await process_frame
	await physics_frame
	await process_frame
	_check(player.get("jumps_used") == 2, "second jump is available in the air")
	_send_key(KEY_SPACE, false)
	await process_frame
	await physics_frame
	_send_key(KEY_SPACE, true)
	await process_frame
	await physics_frame
	await process_frame
	_check(player.get("jumps_used") == 2, "a third jump is rejected")
	_send_key(KEY_SPACE, false)

	player.call("reset_runner")
	player.global_position = Vector2(190.0, 610.0)
	await physics_frame
	await physics_frame
	_send_key(KEY_UP, true)
	await process_frame
	await physics_frame
	await process_frame
	_check(player.get("jumps_used") == 1, "Up is an alternate jump key")
	_send_key(KEY_UP, false)
	await process_frame
	await physics_frame
	player.call("reset_runner")
	player.global_position = Vector2(190.0, 610.0)
	await physics_frame
	await physics_frame
	_send_key(KEY_DOWN, true)
	await process_frame
	await physics_frame
	await process_frame
	_check(player.get("sliding"), "Down enters the slide pose")
	_send_key(KEY_DOWN, false)
	await process_frame
	await physics_frame
	_check(not player.get("sliding"), "releasing Down restores the standing pose")

	game.call("_input", _make_key_event(KEY_ESCAPE, true))
	_check(game.get("state") == 2 and paused, "pause freezes the run")
	game.call("_input", _make_key_event(KEY_ESCAPE, false))
	game.call("_input", _make_key_event(KEY_ESCAPE, true))
	_check(game.get("state") == 1 and not paused, "resume restores the run")

	var pickups: Array = game.get("pickup_pool")
	var coin: Area2D = pickups[0]
	coin.call("activate", 0, player.global_position + Vector2(0.0, -42.0))
	game.call("_on_pickup_body_entered", player, coin)
	_check(game.get("coins_collected") == 1, "coin pickup updates the run")
	_check(game.get("coin_score") == 25 and game.get("coin_combo_count") == 1, "gold coin starts a scoring streak")
	var silver_coin: Area2D = pickups[5]
	silver_coin.call("activate", 4, player.global_position + Vector2(0.0, -42.0))
	game.call("_on_pickup_body_entered", player, silver_coin)
	_check(
		game.get("coins_collected") == 2 and game.get("coin_score") == 75
		and (silver_coin.get("sprite") as Sprite2D).texture == load("res://assets/Sprites/Tiles/Default/coin_silver.png"),
		"silver coin uses its sprite and awards double points"
	)
	for index in range(3):
		var streak_coin: Area2D = pickups[6 + index]
		streak_coin.call("activate", 0, player.global_position + Vector2(0.0, -42.0))
		game.call("_on_pickup_body_entered", player, streak_coin)
	_check(
		game.get("coin_combo_count") == 5 and game.call("_combo_multiplier") == 2
		and game.get("coin_score") == 175,
		"five consecutive pickups increase the combo multiplier"
	)
	game.call("_update_coin_combo", 3.0)
	_check(game.get("coin_combo_count") == 0, "coin streak expires without reducing earned score")

	var shield: Area2D = pickups[1]
	shield.call("activate", 1, player.global_position + Vector2(0.0, -42.0))
	game.call("_on_pickup_body_entered", player, shield)
	_check(player.get("shield_active"), "shield pickup activates protection")
	var magnet: Area2D = pickups[2]
	magnet.call("activate", 2, player.global_position + Vector2(0.0, -42.0))
	game.call("_on_pickup_body_entered", player, magnet)
	_check(player.get("magnet_active"), "magnet pickup activates coin attraction")
	var attracted_coin: Area2D = pickups[3]
	var magnet_target: Vector2 = player.global_position + Vector2(0.0, -42.0)
	attracted_coin.call("activate", 0, magnet_target + Vector2(250.0, 0.0))
	var initial_coin_distance: float = attracted_coin.global_position.distance_to(magnet_target)
	game.call("_process", 0.1)
	_check(attracted_coin.global_position.distance_to(magnet_target) < initial_coin_distance, "magnet pulls nearby coins toward the runner")
	player.set("hearts", 2)
	var heart: Area2D = pickups[4]
	heart.call("activate", 3, player.global_position + Vector2(0.0, -42.0))
	game.call("_on_pickup_body_entered", player, heart)
	_check(player.get("hearts") == 3, "heart pickup restores health")

	var obstacles: Array = game.get("obstacle_pool")
	var shield_hazard: Area2D = obstacles[0]
	shield_hazard.call("activate", 0, player.global_position.x, 610.0)
	await physics_frame
	await physics_frame
	_check(not player.get("shield_active") and game.get("state") == 1, "shield absorbs one obstacle hit")

	game.set("high_score", game.call("_current_score"))
	var first_hazard: Area2D = obstacles[1]
	first_hazard.call("activate", 0, player.global_position.x, 610.0)
	game.call("_on_obstacle_body_entered", player, first_hazard)
	await create_timer(0.1, true).timeout
	_check(player.get("hearts") == 2 and game.get("state") == 1, "first hit removes one heart")
	game.call("_on_obstacle_body_entered", player, first_hazard)
	_check(player.get("hearts") == 2, "invincibility blocks repeat damage")
	await create_timer(1.55).timeout
	var second_hazard: Area2D = obstacles[2]
	second_hazard.call("activate", 0, player.global_position.x, 610.0)
	game.call("_on_obstacle_body_entered", player, second_hazard)
	await create_timer(0.1, true).timeout
	_check(player.get("hearts") == 1 and game.get("state") == 1, "second hit leaves one heart")
	await create_timer(1.55).timeout
	var final_hazard: Area2D = obstacles[3]
	final_hazard.call("activate", 0, player.global_position.x, 610.0)
	game.call("_on_obstacle_body_entered", player, final_hazard)
	await create_timer(0.1, true).timeout
	_check(game.get("state") == 3 and player.get("hearts") == 0, "game over occurs only after three hits")
	_check(game.get("last_hit_obstacle_name") == "spikes" and game.get("last_hit_avoidable"), "death record retains the final obstacle and avoidability")
	game.call("_start_new_run")
	_check(game.get("state") == 1, "restart immediately begins a fresh run")

	var sound_node := game.get("sound_fx") as Node
	for child in sound_node.get_children():
		var audio_player := child as AudioStreamPlayer
		audio_player.stop()
		audio_player.stream = null
	game.free()
	await process_frame
	await create_timer(0.35).timeout
	if failures.is_empty():
		print("Neon Dash smoke test passed.")
		quit(0)
	else:
		push_error("%d Neon Dash smoke test(s) failed." % failures.size())
		quit(1)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: %s" % description)
	else:
		failures.append(description)
		push_error("FAIL: %s" % description)


func _send_key(key: Key, is_pressed: bool) -> void:
	Input.parse_input_event(_make_key_event(key, is_pressed))


func _make_key_event(key: Key, is_pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = is_pressed
	return event
