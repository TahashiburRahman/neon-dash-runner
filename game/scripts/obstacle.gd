extends Area2D

enum Kind { SPIKES, BEAM, MOVING, GAP, BEE }

@onready var hit_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite
@onready var chain: Sprite2D = $Chain

const SPRITES := [
	"res://assets/Sprites/Tiles/Default/spikes.png",
	"res://assets/Sprites/Tiles/Default/weight.png",
	"res://assets/Sprites/Tiles/Default/saw.png",
	"res://assets/Sprites/Tiles/Default/water_top.png",
	"res://assets/Sprites/Enemies/Default/bee_rest.png"
]
const BEE_FRAMES := [
	preload("res://assets/Sprites/Enemies/Default/bee_a.png"),
	preload("res://assets/Sprites/Enemies/Default/bee_b.png")
]
const MOVING_AMPLITUDE := 26.0
const BEE_AMPLITUDE := 8.0

var kind: Kind = Kind.SPIKES
var animation_time := 0.0
var base_y := 0.0


func activate(obstacle_kind: Kind, spawn_x: float, floor_y: float, _seed: int = 0) -> void:
	kind = obstacle_kind
	position = Vector2(spawn_x, floor_y)
	var rectangle := RectangleShape2D.new()
	base_y = -32.0
	sprite.texture = load(SPRITES[kind])
	sprite.visible = true
	sprite.scale = Vector2.ONE
	sprite.position = Vector2(0.0, -32.0)
	chain.visible = kind == Kind.BEAM
	if kind == Kind.SPIKES:
		rectangle.size = Vector2(48.0, 27.0)
		hit_shape.position = Vector2(0.0, -14.0)
		sprite.position = Vector2(0.0, -30.0)
	elif kind == Kind.BEAM:
		rectangle.size = Vector2(40.0, 28.0)
		hit_shape.position = Vector2(0.0, -83.0)
		sprite.position = Vector2(0.0, -79.0)
		sprite.scale = Vector2(0.86, 0.86)
		chain.position = Vector2(0.0, -119.0)
		chain.scale = Vector2(0.42, 0.75)
	elif kind == Kind.MOVING:
		rectangle.size = Vector2(44.0, 42.0)
		hit_shape.position = Vector2(0.0, base_y)
		sprite.position = Vector2(0.0, base_y)
	elif kind == Kind.BEE:
		base_y = -64.0
		rectangle.size = Vector2(36.0, 24.0)
		hit_shape.position = Vector2(0.0, base_y)
		sprite.position = Vector2(0.0, base_y)
		sprite.scale = Vector2(0.7, 0.7)
	else:
		rectangle.size = Vector2(94.0, 15.0)
		hit_shape.position = Vector2(0.0, -2.0)
		sprite.position = Vector2(0.0, -16.0)
		sprite.scale = Vector2(1.7, 0.65)
	animation_time = 0.0
	hit_shape.shape = rectangle
	visible = true
	monitoring = true
	monitorable = true
	set_process(true)
	queue_redraw()


func deactivate() -> void:
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	visible = false
	set_process(false)


func _ready() -> void:
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chain.texture = load("res://assets/Sprites/Tiles/Default/chain.png")
	deactivate()


func _process(delta: float) -> void:
	if kind == Kind.MOVING:
		animation_time += delta
		var offset := sin(animation_time * 2.4) * MOVING_AMPLITUDE
		sprite.position.y = base_y + offset
		hit_shape.position.y = base_y + offset
	elif kind == Kind.BEE:
		animation_time += delta
		var offset := sin(animation_time * 2.2) * BEE_AMPLITUDE
		var frame_index := int(animation_time * 9.0) % BEE_FRAMES.size()
		sprite.texture = BEE_FRAMES[frame_index]
		sprite.position.y = base_y + offset
		hit_shape.position.y = base_y + offset
