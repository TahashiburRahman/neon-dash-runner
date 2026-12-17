extends Area2D

enum Kind { COIN, SHIELD, MAGNET, HEART, SILVER }

@onready var hit_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite

const SPRITES := [
	"res://assets/Sprites/Tiles/Default/coin_gold.png",
	"res://assets/Sprites/Tiles/Default/gem_blue.png",
	"res://assets/Sprites/Tiles/Default/gem_yellow.png",
	"res://assets/Sprites/Tiles/Default/heart.png",
	"res://assets/Sprites/Tiles/Default/coin_silver.png"
]

var kind: Kind = Kind.COIN
var animation_time := 0.0


func activate(pickup_kind: Kind, spawn_position: Vector2) -> void:
	kind = pickup_kind
	position = spawn_position
	var circle := CircleShape2D.new()
	circle.radius = 13.0 if kind == Kind.COIN or kind == Kind.SILVER else 17.0
	hit_shape.shape = circle
	sprite.texture = load(SPRITES[kind])
	sprite.scale = Vector2(0.78, 0.78)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.visible = true
	animation_time = 0.0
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
	deactivate()


func _process(delta: float) -> void:
	animation_time += delta
	sprite.rotation = sin(animation_time * 4.5) * 0.12
	sprite.scale = Vector2.ONE * (0.78 + sin(animation_time * 7.0) * 0.035)
