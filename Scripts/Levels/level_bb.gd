extends Node2D

class_name LevelBb

@export_group("Packed Scenes")
@export_subgroup("Bricks")
@export var square_brick : PackedScene
@export var triangle_brick : PackedScene
@export var circle_brick : PackedScene

@onready var brick_field : BrickField = $Blocks
@onready var global : Globals = Global
@onready var save_manager : SaveManagerApi = SaveManager

func _ready() -> void:
	brick_field.configure([square_brick, triangle_brick, circle_brick])

func _reduce_block_hp(block : StaticBody2D) -> void:
	brick_field.damage_brick(block)
