extends CharacterBody2D

signal jumped
signal landed
signal animation_changed(animation_name: StringName)

const GRAVITY := 2200.0
const JUMP_SPEED := 760.0
const DOUBLE_JUMP_SPEED := 690.0
const COYOTE_DURATION := 0.13
const JUMP_BUFFER_DURATION := 0.14
const INVINCIBILITY_DURATION := 1.5

@onready var standing_shape: CollisionShape2D = $CollisionShape2D
@onready var slide_shape: CollisionShape2D = $SlideShape
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var jumps_used := 0
var sliding := false
var animation_time := 0.0
var shield_active := false
var magnet_active := false
var hearts := 3
var invincibility_time := 0.0
var coyote_time := 0.0
var jump_buffer_time := 0.0
var hit_flash := 0.0
var flip_time := 0.0
var land_time := 0.0
var squash := Vector2.ONE
var dead := false
var bot_jump := false
var bot_slide := false


func _ready() -> void:
	add_to_group("runner")
	floor_snap_length = 8.0
	_build_animations()
	sprite.play("idle")


func _process(delta: float) -> void:
	animation_time += delta
	invincibility_time = maxf(invincibility_time - delta, 0.0)
	hit_flash = maxf(hit_flash - delta, 0.0)
	flip_time = maxf(flip_time - delta, 0.0)
	land_time = maxf(land_time - delta, 0.0)
	sprite.visible = invincibility_time <= 0.0 or fmod(invincibility_time * 16.0, 1.0) < 0.5
	sprite.rotation = TAU * flip_time / 0.22 if flip_time > 0.0 else 0.0
	sprite.scale = sprite.scale.lerp(squash, minf(delta * 13.0, 1.0))
	squash = squash.lerp(Vector2.ONE, minf(delta * 8.0, 1.0))
	_update_animation()


func _physics_process(delta: float) -> void:
	if dead:
		velocity.y += GRAVITY * delta
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		move_and_slide()
		return

	var was_on_floor := is_on_floor()
	if Input.is_action_just_pressed("jump") or bot_jump:
		jump_buffer_time = JUMP_BUFFER_DURATION
		bot_jump = false
	else:
		jump_buffer_time = maxf(jump_buffer_time - delta, 0.0)
	if was_on_floor:
		coyote_time = COYOTE_DURATION
		jumps_used = 0
	else:
		coyote_time = maxf(coyote_time - delta, 0.0)

	if jump_buffer_time > 0.0 and (coyote_time > 0.0 or jumps_used < 2):
		var is_double_jump := coyote_time <= 0.0 and jumps_used > 0
		velocity.y = -DOUBLE_JUMP_SPEED if is_double_jump else -JUMP_SPEED
		jumps_used += 1
		jump_buffer_time = 0.0
		coyote_time = 0.0
		squash = Vector2(0.78, 1.24)
		if is_double_jump:
			flip_time = 0.22
		jumped.emit()

	if (Input.is_action_pressed("slide") or bot_slide) and was_on_floor:
		_set_sliding(true)
	else:
		_set_sliding(false)

	velocity.y += GRAVITY * delta
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	move_and_slide()

	if is_on_floor():
		jumps_used = 0
		if not was_on_floor:
			squash = Vector2(1.25, 0.72)
			land_time = 0.14
			landed.emit()


func bot_press_jump() -> void:
	bot_jump = true


func bot_set_slide(active: bool) -> void:
	bot_slide = active


func take_hit(knockback: Vector2) -> bool:
	if invincibility_time > 0.0 or dead:
		return false
	hearts = maxi(hearts - 1, 0)
	invincibility_time = INVINCIBILITY_DURATION
	hit_flash = 0.18
	velocity = knockback
	_set_sliding(false)
	squash = Vector2(1.25, 0.72)
	if hearts == 0:
		dead = true
		sprite.play("death")
	else:
		sprite.play("hurt")
	return true


func heal() -> bool:
	if hearts >= 3 or dead:
		return false
	hearts += 1
	return true


func reset_runner() -> void:
	velocity = Vector2.ZERO
	jumps_used = 0
	hearts = 3
	invincibility_time = 0.0
	coyote_time = 0.0
	jump_buffer_time = 0.0
	flip_time = 0.0
	land_time = 0.0
	dead = false
	bot_jump = false
	bot_slide = false
	shield_active = false
	magnet_active = false
	sprite.visible = true
	sprite.rotation = 0.0
	_set_sliding(false)
	sprite.play("idle")


func _set_sliding(value: bool) -> void:
	if sliding == value:
		return
	sliding = value
	squash = Vector2(1.12, 0.84) if sliding else Vector2(0.9, 1.12)
	standing_shape.disabled = sliding
	slide_shape.disabled = not sliding


func _build_animations() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", ["idle"], 1.0, true)
	_add_animation(frames, "run", ["walk_a", "walk_b"], 9.0, true)
	_add_animation(frames, "jump", ["jump"], 1.0, false)
	_add_animation(frames, "fall", ["jump"], 1.0, false)
	_add_animation(frames, "slide", ["duck"], 1.0, false)
	_add_animation(frames, "land", ["walk_a"], 1.0, false)
	_add_animation(frames, "hurt", ["hit"], 1.0, false)
	_add_animation(frames, "death", ["hit", "front"], 2.5, false)
	sprite.sprite_frames = frames


func _add_animation(frames: SpriteFrames, animation: StringName, suffixes: Array[String], speed: float, loops: bool) -> void:
	var directory := "res://assets/Sprites/Characters/Default/"
	frames.add_animation(animation)
	frames.set_animation_speed(animation, speed)
	frames.set_animation_loop(animation, loops)
	for suffix in suffixes:
		frames.add_frame(animation, load(directory + "character_beige_" + suffix + ".png"))


func _update_animation() -> void:
	var desired: StringName
	if dead:
		desired = "death"
	elif invincibility_time > 1.32:
		desired = "hurt"
	elif sliding:
		desired = "slide"
	elif not is_on_floor():
		desired = "jump" if velocity.y < 0.0 else "fall"
	elif land_time > 0.0:
		desired = "land"
	else:
		desired = "run"
	if sprite.animation != desired:
		sprite.play(desired)
		animation_changed.emit(desired)
