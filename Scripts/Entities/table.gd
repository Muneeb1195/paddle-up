extends Node2D

class_name PongTable

signal player_scored
signal cpu_scored

@onready var wall: TileMapLayer = $Wall

func _on_player_point_body_entered(_body: Ball) -> void:
	player_scored.emit()

func _on_enemy_point_body_entered(_body: Ball) -> void:
	cpu_scored.emit()
