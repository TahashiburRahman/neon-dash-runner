extends Node

var players: Dictionary = {}


func _ready() -> void:
	var sounds := {
		"jump": "sfx_jump.ogg",
		"land": "sfx_bump.ogg",
		"coin": "sfx_coin.ogg",
		"powerup": "sfx_gem.ogg",
		"hit": "sfx_hurt.ogg",
		"death": "sfx_disappear.ogg",
		"shield": "sfx_magic.ogg",
		"menu": "sfx_select.ogg"
	}
	for sound_name in sounds:
		var player := AudioStreamPlayer.new()
		player.volume_db = -9.0
		player.stream = load("res://assets/Sounds/" + sounds[sound_name])
		add_child(player)
		players[sound_name] = player


func play(sound_name: StringName) -> void:
	var player := players.get(sound_name) as AudioStreamPlayer
	if player:
		player.stop()
		player.play()
