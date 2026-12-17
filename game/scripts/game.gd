extends Node2D

const POOL_SIZE := 10
const FLOOR_Y := 610.0
const START_SPEED := 390.0
const MAX_SPEED := 780.0
const PICKUP_POOL_SIZE := 36
const TEST_SEED := 63047
const COIN_COMBO_TIMEOUT := 2.8
const COINS_PER_MULTIPLIER := 5
const MAX_COMBO_MULTIPLIER := 4
const SILVER_COIN_CHANCE := 0.25
const SaveStore = preload("res://scripts/save_data.gd")
const SoundFxScript = preload("res://scripts/sound_fx.gd")
const HEART_FULL: Texture2D = preload("res://assets/Sprites/Tiles/Default/hud_heart.png")
const HEART_EMPTY: Texture2D = preload("res://assets/Sprites/Tiles/Default/hud_heart_empty.png")

enum RunState { MENU, PLAYING, PAUSED, OVER }

@export var obstacle_scene: PackedScene
@export var pickup_scene: PackedScene
@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera2D
@onready var backdrop: ParallaxBackground = $CityBackdrop
@onready var particle_renderer: Node2D = $ParticleRenderer
@onready var ground_tiles: Node2D = $GroundTiles

var obstacle_pool: Array[Area2D] = []
var pickup_pool: Array[Area2D] = []
var rng := RandomNumberGenerator.new()
var sound_fx: Node
var obstacle_timer := 1.3
var coin_timer := 1.0
var powerup_timer := 9.0
var world_speed := START_SPEED
var elapsed := 0.0
var distance_score := 0.0
var coins_collected := 0
var coin_score := 0
var coin_combo_count := 0
var coin_combo_timer := 0.0
var high_score := 0
var shield_time := 0.0
var magnet_time := 0.0
var shake_time := 0.0
var hit_stop_time := 0.0
var trail_timer := 0.0
var test_bot_enabled := false
var test_round := 0
var test_stage := 0
var test_elapsed := 0.0
var test_fps_timer := 0.0
var test_bad_fps_count := 0
var test_hit_index := 0
var test_log: FileAccess
var test_shots_path := ""
var last_hit_obstacle_name := "none"
var last_hit_avoidable := true
var state: RunState = RunState.MENU
var hud: Control
var menu_overlay: Control
var pause_overlay: Control
var over_overlay: Control
var score_label: Label
var coins_label: Label
var best_label: Label
var status_label: Label
var combo_label: Label
var heart_icons: Array[TextureRect] = []
var hit_flash_overlay: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_setup_input()
	sound_fx = SoundFxScript.new()
	add_child(sound_fx)
	player.jumped.connect(_on_player_jumped)
	player.landed.connect(_on_player_landed)
	high_score = SaveStore.load_high_score()
	rng.randomize()
	for index in range(POOL_SIZE):
		var obstacle := obstacle_scene.instantiate() as Area2D
		obstacle.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(obstacle)
		obstacle_pool.append(obstacle)
		obstacle.body_entered.connect(_on_obstacle_body_entered.bind(obstacle))
	for index in range(PICKUP_POOL_SIZE):
		var pickup := pickup_scene.instantiate() as Area2D
		pickup.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(pickup)
		pickup_pool.append(pickup)
		pickup.body_entered.connect(_on_pickup_body_entered.bind(pickup))
	_build_ui()
	player.set_physics_process(false)
	_set_state(RunState.MENU)
	_update_hud()
	queue_redraw()


func _process(delta: float) -> void:
	if hit_stop_time > 0.0:
		hit_stop_time -= delta
		if hit_stop_time <= 0.0:
			get_tree().paused = state == RunState.PAUSED
		return
	if state == RunState.PAUSED:
		return
	if state == RunState.OVER:
		_bot_process(delta)
		return
	var is_running := state == RunState.PLAYING
	var scenery_speed := world_speed if is_running else 16.0
	backdrop.advance(delta, scenery_speed)
	var grass := ground_tiles.get_node("Grass") as Sprite2D
	var road := ground_tiles.get_node("Stone") as Sprite2D
	var grass_region := grass.region_rect
	var road_region := road.region_rect
	grass_region.position.x = fposmod(grass_region.position.x + scenery_speed * delta, 64.0)
	road_region.position.x = fposmod(road_region.position.x + scenery_speed * delta, 64.0)
	grass.region_rect = grass_region
	road.region_rect = road_region
	if not is_running:
		return
	_update_screen_shake(delta)
	elapsed += delta
	world_speed = minf(START_SPEED + elapsed * 10.0, MAX_SPEED)
	distance_score += world_speed * delta / 20.0
	_update_coin_combo(delta)
	trail_timer -= delta
	if trail_timer <= 0.0:
		_emit_burst(player.global_position + Vector2(-22.0, -26.0), 2, Color(0.55, 0.85, 1.0, 0.5))
		trail_timer = 0.18
	if shield_time > 0.0:
		shield_time = maxf(shield_time - delta, 0.0)
		if shield_time == 0.0:
			player.shield_active = false
	if magnet_time > 0.0:
		magnet_time = maxf(magnet_time - delta, 0.0)
		if magnet_time == 0.0:
			player.magnet_active = false
	obstacle_timer -= delta
	if obstacle_timer <= 0.0:
		_spawn_obstacle()
		obstacle_timer = rng.randf_range(1.8, 2.2)
	coin_timer -= delta
	if coin_timer <= 0.0:
		_spawn_coin_row()
		coin_timer = rng.randf_range(1.1, 1.8)
	powerup_timer -= delta
	if powerup_timer <= 0.0:
		_spawn_powerup()
		powerup_timer = rng.randf_range(9.0, 13.0)
	for obstacle in obstacle_pool:
		if obstacle.visible:
			obstacle.position.x -= world_speed * delta
			if obstacle.position.x < -140.0:
				obstacle.deactivate()
	for pickup in pickup_pool:
		if pickup.visible:
			pickup.position.x -= world_speed * delta
			if player.magnet_active and pickup.kind == PickupKind.COIN:
				var magnet_target := player.global_position + Vector2(0.0, -42.0)
				if pickup.global_position.distance_to(magnet_target) < 290.0:
					pickup.global_position = pickup.global_position.move_toward(magnet_target, 570.0 * delta)
			if pickup.position.x < -100.0:
				pickup.deactivate()
	_update_hud()
	_bot_process(delta)


func _spawn_obstacle() -> void:
	for obstacle in obstacle_pool:
		if not obstacle.visible:
			var obstacle_kind := rng.randi_range(ObstacleKind.SPIKES, ObstacleKind.BEE)
			obstacle.activate(obstacle_kind, 1380.0, FLOOR_Y)
			return


func _spawn_coin_row() -> void:
	for index in range(5):
		var pickup := _get_free_pickup()
		if pickup == null:
			return
		var arc := sin(PI * float(index) / 4.0) * 26.0
		var kind := PickupKind.COIN
		if index == 2 and rng.randf() < SILVER_COIN_CHANCE:
			kind = PickupKind.SILVER
		pickup.activate(kind, Vector2(1380.0 + index * 52.0, FLOOR_Y - 96.0 - arc))


func _spawn_powerup() -> void:
	var pickup := _get_free_pickup()
	if pickup == null:
		return
	var kind := PickupKind.SHIELD
	if player.hearts < 3 and rng.randf() < 0.08:
		kind = PickupKind.HEART
	else:
		kind = PickupKind.SHIELD if rng.randf() < 0.5 else PickupKind.MAGNET
	pickup.activate(kind, Vector2(1380.0, FLOOR_Y - 108.0))


func _get_free_pickup() -> Area2D:
	for pickup in pickup_pool:
		if not pickup.visible:
			return pickup
	return null


func _on_pickup_body_entered(body: Node2D, pickup: Area2D) -> void:
	if body != player:
		return
	if pickup.kind == PickupKind.COIN or pickup.kind == PickupKind.SILVER:
		_collect_coin(pickup)
	elif pickup.kind == PickupKind.HEART:
		if player.heal():
			_emit_burst(pickup.global_position, 10, Color(1.0, 0.35, 0.48))
			sound_fx.play("powerup")
	else:
		var powerup_duration := 8.0
		if pickup.kind == PickupKind.SHIELD:
			player.shield_active = true
			shield_time = powerup_duration
		else:
			player.magnet_active = true
			magnet_time = powerup_duration
		_emit_burst(pickup.global_position, 12, Color(0.29, 0.90, 1.0) if pickup.kind == PickupKind.SHIELD else Color(1.0, 0.38, 0.82))
		sound_fx.play("powerup")
	pickup.deactivate()


func _collect_coin(pickup: Area2D) -> void:
	var previous_multiplier := _combo_multiplier()
	coin_combo_count = coin_combo_count + 1 if coin_combo_timer > 0.0 else 1
	coin_combo_timer = COIN_COMBO_TIMEOUT
	var multiplier := _combo_multiplier()
	var coin_value := 2 if pickup.kind == PickupKind.SILVER else 1
	coins_collected += 1
	coin_score += 25 * coin_value * multiplier
	var coin_color := Color(0.7, 0.88, 1.0) if pickup.kind == PickupKind.SILVER else Color(1.0, 0.72, 0.20)
	_emit_burst(pickup.global_position, 7 if coin_value == 2 else 5, coin_color)
	sound_fx.play("coin")
	if multiplier > previous_multiplier:
		_emit_burst(player.global_position + Vector2(0.0, -46.0), 12, Color(0.3, 0.92, 1.0))
		sound_fx.play("powerup")


func _update_coin_combo(delta: float) -> void:
	if coin_combo_timer <= 0.0:
		return
	coin_combo_timer = maxf(coin_combo_timer - delta, 0.0)
	if coin_combo_timer == 0.0:
		coin_combo_count = 0


func _combo_multiplier() -> int:
	if coin_combo_count <= 0:
		return 1
	return mini(1 + floori(float(coin_combo_count) / float(COINS_PER_MULTIPLIER)), MAX_COMBO_MULTIPLIER)


func _on_obstacle_body_entered(body: Node2D, obstacle: Area2D) -> void:
	if body == player and state == RunState.PLAYING:
		if player.shield_active:
			player.shield_active = false
			shield_time = 0.0
			obstacle.deactivate()
			_trigger_screen_shake()
			_emit_burst(player.global_position + Vector2(0.0, -42.0), 20, Color(0.28, 0.89, 1.0))
			sound_fx.play("shield")
		else:
			_apply_hit(obstacle)


func _apply_hit(obstacle: Area2D, avoidable: bool = true) -> void:
	if state != RunState.PLAYING or player.invincibility_time > 0.0:
		return
	var obstacle_name := "unknown"
	if is_instance_valid(obstacle):
		obstacle_name = ObstacleKind.keys()[int(obstacle.get("kind"))].to_lower()
	if not player.take_hit(Vector2(-180.0, -220.0)):
		return
	last_hit_obstacle_name = obstacle_name
	last_hit_avoidable = avoidable
	_log_test_event(
		"HIT obstacle=%s speed=%.1f position=(%.1f,%.1f) avoidable=%s hearts=%d"
		% [obstacle_name, world_speed, player.global_position.x, player.global_position.y, avoidable, player.hearts]
	)
	_trigger_screen_shake()
	hit_stop_time = 0.07
	get_tree().paused = true
	hit_flash_overlay.visible = true
	hit_flash_overlay.color = Color(1.0, 0.04, 0.11, 0.43)
	var flash_tween := create_tween()
	flash_tween.tween_property(hit_flash_overlay, "color:a", 0.0, 0.32)
	flash_tween.tween_callback(func() -> void: hit_flash_overlay.visible = false)
	sound_fx.play("hit")
	_emit_burst(player.global_position + Vector2(0.0, -42.0), 14, Color(1.0, 0.3, 0.42))
	_update_hud()
	if player.hearts <= 0:
		_end_run()


func _end_run() -> void:
	for obstacle in obstacle_pool:
		obstacle.deactivate()
	for pickup in pickup_pool:
		pickup.deactivate()
	var score := _current_score()
	if score > high_score:
		high_score = score
		SaveStore.save_high_score(high_score)
	sound_fx.play("death")
	_emit_burst(player.global_position + Vector2(0.0, -46.0), 24, Color(1.0, 0.31, 0.68))
	_log_test_event(
		"DEATH obstacle=%s speed=%.1f position=(%.1f,%.1f) avoidable=%s"
		% [last_hit_obstacle_name, world_speed, player.global_position.x, player.global_position.y, last_hit_avoidable]
	)
	_set_state(RunState.OVER)
	_update_hud()


func _restart() -> void:
	get_tree().paused = false
	elapsed = 0.0
	distance_score = 0.0
	coins_collected = 0
	coin_score = 0
	coin_combo_count = 0
	coin_combo_timer = 0.0
	world_speed = START_SPEED
	obstacle_timer = 1.0
	coin_timer = 0.8
	powerup_timer = 9.0
	shield_time = 0.0
	magnet_time = 0.0
	last_hit_obstacle_name = "none"
	last_hit_avoidable = true
	for obstacle in obstacle_pool:
		obstacle.deactivate()
	for pickup in pickup_pool:
		pickup.deactivate()
	player.global_position = Vector2(190.0, FLOOR_Y)
	player.reset_runner()
	_set_state(RunState.PLAYING)
	_update_hud()


func _current_score() -> int:
	return int(distance_score) + coin_score


func _on_player_jumped() -> void:
	sound_fx.play("jump")
	if player.jumps_used == 1:
		_emit_burst(player.global_position + Vector2(0.0, 0.0), 5, Color(0.7, 0.9, 1.0))


func _on_player_landed() -> void:
	sound_fx.play("land")
	_emit_burst(player.global_position + Vector2(0.0, -3.0), 8, Color(0.75, 0.82, 0.95))


func _emit_burst(origin: Vector2, count: int, color: Color) -> void:
	particle_renderer.burst(origin, count, color)


func _trigger_screen_shake() -> void:
	shake_time = 0.28


func _update_screen_shake(delta: float) -> void:
	if shake_time > 0.0:
		shake_time = maxf(shake_time - delta, 0.0)
		var intensity := 9.0 * shake_time / 0.28
		camera.offset = Vector2(rng.randf_range(-intensity, intensity), rng.randf_range(-intensity, intensity))
	else:
		camera.offset = Vector2.ZERO


enum ObstacleKind { SPIKES, BEAM, MOVING, GAP, BEE }
enum PickupKind { COIN, SHIELD, MAGNET, HEART, SILVER }


func _setup_input() -> void:
	_add_key_action("jump", [KEY_SPACE, KEY_UP])
	_add_key_action("slide", [KEY_DOWN])
	_add_key_action("pause", [KEY_ESCAPE])
	_add_joy_button("jump", JOY_BUTTON_A)
	_add_joy_button("slide", JOY_BUTTON_B)
	_add_joy_button("pause", JOY_BUTTON_START)
	_add_joy_axis("jump", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("slide", JOY_AXIS_LEFT_Y, 1.0)


func _add_key_action(action: StringName, keys: Array[Key]) -> void:
	_ensure_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)


func _add_joy_button(action: StringName, button: JoyButton) -> void:
	_ensure_action(action)
	var event := InputEventJoypadButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


func _add_joy_axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	_ensure_action(action)
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)


func _ensure_action(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.15)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)

	score_label = _make_label(26, Color(0.72, 0.97, 1.0))
	score_label.position = Vector2(34.0, 24.0)
	hud.add_child(score_label)
	var heart_row := HBoxContainer.new()
	heart_row.position = Vector2(34.0, 96.0)
	heart_row.add_theme_constant_override("separation", 3)
	hud.add_child(heart_row)
	for index in range(3):
		var heart := TextureRect.new()
		heart.texture = HEART_FULL
		heart.custom_minimum_size = Vector2(30.0, 30.0)
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart_row.add_child(heart)
		heart_icons.append(heart)
	coins_label = _make_label(18, Color(1.0, 0.79, 0.35))
	coins_label.position = Vector2(36.0, 62.0)
	hud.add_child(coins_label)
	best_label = _make_label(20, Color(1.0, 0.46, 0.83))
	best_label.position = Vector2(990.0, 27.0)
	best_label.size = Vector2(230.0, 32.0)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(best_label)
	status_label = _make_label(17, Color(0.48, 0.91, 1.0))
	status_label.position = Vector2(880.0, 65.0)
	status_label.size = Vector2(340.0, 30.0)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(status_label)
	combo_label = _make_label(17, Color(0.48, 0.91, 1.0))
	combo_label.position = Vector2(36.0, 132.0)
	combo_label.visible = false
	hud.add_child(combo_label)
	var pause_button := _make_button("PAUSE", Vector2(106.0, 42.0))
	pause_button.position = Vector2(1140.0, 107.0)
	pause_button.pressed.connect(_pause_run)
	hud.add_child(pause_button)

	menu_overlay = _make_overlay(
		"NEON DASH",
		"RUN THE CITY. CHASE THE LIGHT.",
		[
			{"text": "START RUN", "action": Callable(self, "_start_new_run")},
		],
		"SPACE / UP  JUMP   •   DOWN  SLIDE",
		Vector2(500.0, 390.0)
	)
	layer.add_child(menu_overlay)
	pause_overlay = _make_overlay(
		"PAUSED",
		"TAKE A BREATHER, RUNNER.",
		[
			{"text": "RESUME", "action": Callable(self, "_resume_run")},
			{"text": "RESTART RUN", "action": Callable(self, "_start_new_run")},
			{"text": "MAIN MENU", "action": Callable(self, "_return_to_menu")},
		],
		"ESC / START  RESUME",
		Vector2(470.0, 390.0)
	)
	layer.add_child(pause_overlay)
	over_overlay = _make_overlay(
		"RUN OVER",
		"THE CITY NEVER STOPS. NEITHER DO YOU.",
		[
			{"text": "RUN AGAIN", "action": Callable(self, "_start_new_run")},
			{"text": "MAIN MENU", "action": Callable(self, "_return_to_menu")},
		],
		"SPACE / A  RUN AGAIN",
		Vector2(500.0, 400.0)
	)
	layer.add_child(over_overlay)
	hit_flash_overlay = ColorRect.new()
	hit_flash_overlay.color = Color(1.0, 0.04, 0.11, 0.0)
	hit_flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_flash_overlay.visible = false
	layer.add_child(hit_flash_overlay)


func _make_overlay(
	title_text: String,
	subtitle_text: String,
	button_specs: Array[Dictionary],
	hint_text: String,
	minimum_size: Vector2
) -> Control:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.07, 0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = minimum_size
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.055, 0.13, 0.97)
	panel_style.border_color = Color(0.14, 0.78, 0.94, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.set_content_margin_all(34.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var title := _make_label(42, Color(0.31, 0.94, 1.0))
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var subtitle := _make_label(15, Color(0.67, 0.77, 0.96))
	subtitle.text = subtitle_text
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(subtitle)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 5.0
	content.add_child(spacer)
	for button_spec in button_specs:
		var button := _make_button(button_spec["text"], Vector2(0.0, 50.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(button_spec["action"])
		content.add_child(button)
	var hint := _make_label(14, Color(0.56, 0.72, 0.88))
	hint.text = hint_text
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)
	var best := _make_label(15, Color(1.0, 0.52, 0.84))
	best.name = "BestScore"
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(best)
	return overlay


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.015, 0.02, 0.07, 0.95))
	label.add_theme_constant_override("outline_size", 2)
	label.size = Vector2(320.0, 34.0)
	return label


func _make_button(text: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color(0.84, 0.97, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.14, 0.24)
	normal.border_color = Color(0.12, 0.67, 0.85)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	normal.set_content_margin_all(10.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.08, 0.24, 0.35)
	hover.border_color = Color(0.34, 0.94, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.12, 0.33, 0.43)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	return button


func _set_state(next_state: RunState) -> void:
	state = next_state
	get_tree().paused = state == RunState.PAUSED
	player.set_physics_process(state == RunState.PLAYING)
	if state != RunState.PLAYING:
		shake_time = 0.0
		camera.offset = Vector2.ZERO
	hud.visible = state == RunState.PLAYING
	menu_overlay.visible = state == RunState.MENU
	pause_overlay.visible = state == RunState.PAUSED
	over_overlay.visible = state == RunState.OVER
	if state == RunState.MENU:
		_focus_first_button(menu_overlay)
	elif state == RunState.PAUSED:
		_focus_first_button(pause_overlay)
	elif state == RunState.OVER:
		_focus_first_button(over_overlay)


func _focus_first_button(overlay: Control) -> void:
	var buttons := overlay.find_children("*", "Button", true, false)
	if not buttons.is_empty():
		(buttons[0] as Button).grab_focus()


func _update_hud() -> void:
	if not is_instance_valid(score_label):
		return
	var score := _current_score()
	var score_text := "SCORE  %06d" % score
	if score_label.text != score_text:
		score_label.text = score_text
		score_label.scale = Vector2(1.12, 1.12)
		create_tween().tween_property(score_label, "scale", Vector2.ONE, 0.16)
	for index in range(heart_icons.size()):
		var texture := HEART_FULL if index < player.hearts else HEART_EMPTY
		if heart_icons[index].texture != texture:
			heart_icons[index].texture = texture
			heart_icons[index].scale = Vector2(1.25, 1.25)
			create_tween().tween_property(heart_icons[index], "scale", Vector2.ONE, 0.2)
	coins_label.text = "COINS  %03d" % coins_collected
	var combo_text := "STREAK  x%d" % _combo_multiplier()
	combo_label.visible = coin_combo_count > 0
	if coin_combo_count > 0 and combo_label.text != combo_text:
		combo_label.text = combo_text
		combo_label.scale = Vector2(1.14, 1.14)
		create_tween().tween_property(combo_label, "scale", Vector2.ONE, 0.18)
	best_label.text = "BEST  %06d" % maxi(high_score, score)
	var effects: Array[String] = []
	if player.shield_active:
		effects.append("SHIELD")
	if player.magnet_active:
		effects.append("MAGNET")
	status_label.text = "  •  ".join(effects) if not effects.is_empty() else "SPACE / A  JUMP     DOWN / B  SLIDE"
	if state == RunState.OVER:
		_set_overlay_best(over_overlay, "SCORE  %06d     BEST  %06d" % [score, high_score])
	_set_overlay_best(menu_overlay, "BEST SCORE  %06d" % high_score)


func _set_overlay_best(overlay: Control, text: String) -> void:
	var best := overlay.find_child("BestScore", true, false) as Label
	if best:
		best.text = text


func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_start_test_bot()
		get_viewport().set_input_as_handled()
		return
	if state == RunState.OVER and event.is_action_pressed("jump"):
		_start_new_run()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if state == RunState.PLAYING:
		_pause_run()
	elif state == RunState.PAUSED:
		_resume_run()
	get_viewport().set_input_as_handled()


func _start_new_run() -> void:
	get_tree().paused = false
	_restart()


func _pause_run() -> void:
	if state == RunState.PLAYING:
		_set_state(RunState.PAUSED)


func _resume_run() -> void:
	if state == RunState.PAUSED:
		_set_state(RunState.PLAYING)


func _return_to_menu() -> void:
	get_tree().paused = false
	for obstacle in obstacle_pool:
		obstacle.deactivate()
	for pickup in pickup_pool:
		pickup.deactivate()
	player.global_position = Vector2(190.0, FLOOR_Y)
	player.reset_runner()
	elapsed = 0.0
	distance_score = 0.0
	coins_collected = 0
	coin_score = 0
	coin_combo_count = 0
	coin_combo_timer = 0.0
	_set_state(RunState.MENU)


func _start_test_bot() -> void:
	if not OS.is_debug_build():
		return
	test_bot_enabled = true
	get_tree().debug_collisions_hint = true
	test_round = 1
	test_shots_path = ProjectSettings.globalize_path("res://../test_shots")
	DirAccess.make_dir_recursive_absolute(test_shots_path)
	test_log = FileAccess.open(test_shots_path.path_join("bot-test.log"), FileAccess.WRITE)
	if test_log == null:
		push_error("Could not create the bot test log.")
		test_bot_enabled = false
		return
	_log_test_event("BOT_START seed=%d rounds=3 target_fps=60" % TEST_SEED)
	_start_bot_round()


func _start_bot_round() -> void:
	rng.seed = TEST_SEED + test_round
	test_elapsed = 0.0
	test_fps_timer = 0.0
	test_stage = 0
	test_hit_index = 0
	_log_test_event("ROUND %d seed=%d" % [test_round, TEST_SEED + test_round])
	_restart()


func _bot_process(delta: float) -> void:
	if not test_bot_enabled:
		return
	if state == RunState.OVER:
		test_elapsed += delta
		if test_elapsed >= 1.0:
			if test_round < 3:
				test_round += 1
				_start_bot_round()
			else:
				test_bot_enabled = false
				_log_test_event("BOT_COMPLETE rounds=3 fps_below_58=%d" % test_bad_fps_count)
				if test_log:
					test_log.flush()
					test_log.close()
		return
	if state != RunState.PLAYING:
		return
	test_elapsed += delta
	test_fps_timer += delta
	if test_fps_timer >= 1.0:
		test_fps_timer -= 1.0
		var fps := Engine.get_frames_per_second()
		_log_test_event("FPS round=%d value=%d" % [test_round, fps])
		if fps < 58:
			test_bad_fps_count += 1

	_bot_avoid_obstacles()
	match test_stage:
		0:
			if test_elapsed >= 0.25:
				_capture_test_shot("running")
				test_stage = 1
		1:
			if test_elapsed >= 0.55:
				player.bot_press_jump()
				test_stage = 2
		2:
			if test_elapsed >= 0.70:
				_capture_test_shot("jumping")
				test_stage = 3
		3:
			if test_elapsed >= 1.35:
				player.bot_set_slide(true)
				_capture_test_shot("sliding")
				test_stage = 4
		4:
			if test_elapsed >= 1.60:
				player.bot_set_slide(false)
				test_stage = 5
		5, 6, 7:
			var hit_due := 2.15 + float(test_hit_index) * 1.75
			if test_elapsed >= hit_due and player.invincibility_time <= 0.0:
				var hazard := obstacle_pool[POOL_SIZE - 1]
				hazard.activate(ObstacleKind.SPIKES, player.global_position.x, FLOOR_Y)
				_apply_hit(hazard, true)
				hazard.deactivate()
				_capture_test_shot("hit")
				test_hit_index += 1
				test_stage = mini(test_stage + 1, 7)
				if state == RunState.OVER:
					_capture_test_shot("game-over")


func _bot_avoid_obstacles() -> void:
	var nearest: Area2D
	var nearest_distance := INF
	for obstacle in obstacle_pool:
		if not obstacle.visible:
			continue
		var distance := obstacle.position.x - player.position.x
		if distance > 0.0 and distance < nearest_distance:
			nearest = obstacle
			nearest_distance = distance
	if nearest == null or nearest_distance > world_speed * 0.9:
		player.bot_set_slide(false)
		return
	if nearest.kind == ObstacleKind.BEAM or nearest.kind == ObstacleKind.BEE:
		player.bot_set_slide(true)
	elif player.jumps_used == 0:
		player.bot_set_slide(false)
		player.bot_press_jump()


func _capture_test_shot(label: String) -> void:
	if not test_bot_enabled:
		return
	call_deferred("_save_test_shot", label)


func _save_test_shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var file_path := test_shots_path.path_join("round_%d_%s.png" % [test_round, label])
	var error := image.save_png(file_path)
	if error != OK:
		push_error("Could not save bot screenshot: %s" % file_path)
		_log_test_event("SCREENSHOT_ERROR path=%s code=%d" % [file_path, error])
	else:
		_log_test_event("SCREENSHOT path=%s" % file_path)


func _log_test_event(message: String) -> void:
	if test_log:
		test_log.store_line(message)
		test_log.flush()
	print(message)
